extends "res://tests/base_test.gd"
## The rows that what he got unlocked (FreshRows, docs/design/gear.md): what counts as new and to whom, till when, what the prompt and the window say of it; and
## that a row pressed in an open window stays under the pointer, whatever opens above it (Crafting.in_place).

const SILVER: Array[StringName] = [&"pickaxe_t2", &"sickle_t2", &"armor_t2", &"hat_t2", &"axe_t2"]
const VIEW: Vector2i = Vector2i(480, 270)


func run() -> Array[String]:
	_check_what_is_new()
	_check_who_knows()
	_check_guest()
	_check_in_place()
	_check_second_click()
	_check_marks()
	_check_first_silver()
	_check_frame()
	_check_talent_to_cut()
	_check_words()
	return failures


## A bag that has had what the first evening brings: iron and copper.
func _bag(more: Array[StringName] = []) -> Inventory:
	var inv: Inventory = Inventory.new()
	for id: StringName in ([&"log", &"planks", &"stone_a", &"ore_iron", &"ingot_iron", &"ore_copper", &"ingot_copper"] as Array[StringName]) + more:
		inv.note_seen(id)
	return inv


func _no_planks() -> Inventory:
	var inv: Inventory = _bag()
	inv.seen.erase(&"planks")
	return inv


func _ids(rows: Array[Crafting.Recipe]) -> Array[StringName]:
	var out: Array[StringName] = []
	for r: Crafting.Recipe in rows:
		out.append(r.id)
	return out


func _check_what_is_new() -> void:
	for class_id: String in Config.CLASS_WEAPONS:
		var inv: Inventory = _bag()
		var rows: FreshRows = FreshRows.new()
		check_eq(rows.look(inv, class_id).size(), 0, class_id + ": the first look knows what it finds")
		check_eq(rows.count(Crafting.ANVIL), 0, class_id + ": and nothing is new")
		inv.add(&"ore_silver", 2)
		var got: Array[StringName] = _ids(rows.look(inv, class_id))
		check_eq(rows.look(inv, class_id).size(), 0, class_id + ": told once")
		inv.add(&"ingot_silver", 1)
		check_eq(rows.look(inv, class_id).size(), 0, class_id + ": its bar opens nothing more")
		var want: Array[StringName] = SILVER + ([&"ingot_silver"] as Array[StringName])
		var own: StringName = Vow.silver(class_id)
		if not want.has(own):
			want.append(own)
		got.sort()
		want.sort()
		check_eq(got, want, class_id + ": the ore opens its bar, the tools, the armour and his own weapon, not the others'")
		check_eq(rows.count(Crafting.ANVIL), want.size(), class_id + ": so many wait at the anvil")
		check_eq(rows.count(Crafting.WORKBENCH), 0, class_id + ": and none elsewhere")
		var worn: ItemStack = ItemStack.new(&"armor_t1", 1, 0)
		worn.durability = 1
		inv.slots[5] = worn
		inv.note_seen(&"armor_t1")
		inv.add(&"crystal_fire", 2)
		var last: Array[StringName] = _ids(rows.look(inv, class_id))
		check(not last.any(func(id: StringName) -> bool: return Crafting.recipe(id).is_repair() or Crafting.recipe(id).enchants()), "%s: no repair, no element on a piece (%s)" % [class_id, last])


## A character loaded, a guest (his bag comes with the host's first inventory), another bag; and a station never opened, of which all would be new.
func _check_who_knows() -> void:
	var rows: FreshRows = FreshRows.new()
	var guest: Inventory = Inventory.new()
	check_eq(rows.look(guest, "paladin").size(), 0, "an empty bag: no look yet")
	for id: StringName in _bag([&"ore_silver", &"ingot_silver"] as Array[StringName]).seen:
		guest.note_seen(id)
	check(rows.look(guest, "paladin").is_empty() and rows.count(Crafting.ANVIL) == 0, "what comes with the first inventory he brought along")
	guest.note_seen(&"hide_fine")
	guest.note_seen(&"rare_essence")
	check_eq(_ids(rows.look(guest, "paladin")), [&"armor_rare"] as Array[StringName], "what comes after it is new (the snare of the same hide is the archer's)")
	check(rows.look(_bag(), "paladin").is_empty() and rows.count(Crafting.ANVIL) == 0, "another bag: from the start")
	var bare: Inventory = Inventory.new()
	bare.note_seen(&"log")
	rows.look(bare, "paladin")
	bare.note_seen(&"ore_iron")
	bare.note_seen(&"ingot_iron")
	check(not rows.look(bare, "paladin").is_empty() and rows.count(Crafting.ANVIL) == 0, "an anvil he never stood at has nothing new to say")
	rows.meet(Crafting.ANVIL)
	bare.note_seen(&"ore_copper")
	check(rows.look(bare, "paladin").has(Crafting.recipe(&"armor_t1")) and rows.count(Crafting.ANVIL) > 1, "once he has, it has: the copper's bar, and the armour of it")
	var away: Inventory = Inventory.new()
	for id: StringName in [&"log", &"planks", &"stone_a"] as Array[StringName]:
		away.note_seen(id)
	rows = FreshRows.new()
	rows.look(away, "paladin")
	for id: StringName in [&"ore_iron", &"ingot_iron"] as Array[StringName]:
		away.note_seen(id)
		rows.look(away, "paladin")
		check_eq(rows.count(Crafting.WORKBENCH), 2, "%s, away from the bench: the anvil and the chest wait there till he has had them in view" % id)


## A guest: what the host's inventories bring, as they are sent (SessionClient.take_inventory), with his character loaded here before them and without; and what he has made there,
## which comes with a later one, his window open (planks: of a bar its ore told him all).
func _check_guest() -> void:
	for loaded: bool in [true, false]:
		var label: String = "a guest, his character %s" % ("loaded" if loaded else "not here yet")
		var hosts: Inventory = _no_planks()
		hosts.add(&"log", 3)
		var mine: Inventory = _no_planks() if loaded else Inventory.new()
		mine.note_seen(&"sword")
		var rows: FreshRows = FreshRows.new()
		rows.look(mine, "paladin")
		SessionClient.take_inventory(mine, NetProtocol.decode_inventory(NetProtocol.encode_inventory(hosts, 0)), 0)
		rows.look(mine, "paladin")
		check(rows.count(Crafting.ANVIL) == 0 and rows.count(Crafting.WORKBENCH) == 0, label + ": nothing is new as he comes in")
		var panel: CraftingPanel = _panel(mine, "paladin", rows, Crafting.WORKBENCH)
		mine.changed.connect(panel.refresh)  # as the HUD does
		var sawn: Crafting.Recipe = Crafting.recipe(&"planks")
		var had: int = panel.recipes.size()
		panel.selected = panel.recipes.find(sawn)
		var at: Vector2 = Vector2(panel.row_rect(panel.selected).get_center())
		check(Crafting.craft(sawn, "paladin", hosts).ok(), "setup: the host made it")
		SessionClient.take_inventory(mine, NetProtocol.decode_inventory(NetProtocol.encode_inventory(hosts, 0)), 0)
		panel.came(rows.look(mine, "paladin"))
		check(panel.recipes.size() > had and rows.count(Crafting.WORKBENCH) == panel.recipes.size() - had, label + ": what the host made for him opens its rows")
		check(panel.recipes[panel.row_at(at)] == sawn, label + ": the one he pressed stays where it was")
		panel.close()


## The anvil as the first silver ore opens it: his own silver weapon is in view, and the frame on it once the ore is enough; who has had one sees as many of
## the new rows as there is room for.
func _check_first_silver() -> void:
	for class_id: String in Config.CLASS_WEAPONS:
		var own: StringName = Vow.silver(class_id)
		for ores: int in [1, 4]:
			var panel: CraftingPanel = _first_silver(class_id, ores)
			var at: int = panel.recipes.find(Crafting.recipe(own))
			check(panel.in_view(at) and panel.fresh.has(panel.recipes[at]), "%s, %d ores: his own silver weapon is in view" % [class_id, ores])
			check_eq(panel.recipes[panel.selected].id, own if ores == 4 else &"ingot_silver", "%s, %d ores: and the frame is on what they make" % [class_id, ores])
			check_eq(panel.recipes.find(Crafting.recipe(&"axe_t2")), panel.recipes.find(Crafting.recipe(&"hat_t2")) + 1, class_id + ": the silver axe under the silver hat")
			panel.close()
		var had: CraftingPanel = _first_silver(class_id, 1, own)
		var most: int = 0
		for to: int in had.recipes.size() - had.fit() + 1:
			most = maxi(most, had._fresh_among(to, to + had.fit()))
		check_eq(had._fresh_among(had.first, had.first + had.fit()), most, class_id + ": one who has had it sees the most of them")
		had.close()


func _first_silver(class_id: String, ores: int, had: StringName = &"") -> CraftingPanel:
	var inv: Inventory = _bag([&"armor_t1", &"hat_t1"] as Array[StringName])
	inv.add(&"planks", 2)
	if not had.is_empty():
		inv.note_seen(had)
	var rows: FreshRows = FreshRows.new()
	rows.look(inv, class_id)
	inv.add(&"ore_silver", ores)
	rows.look(inv, class_id)
	return _panel(inv, class_id, rows)


func _rows(names: String) -> Array[Crafting.Recipe]:
	var out: Array[Crafting.Recipe] = []
	for n: String in names.split(" ", false):
		if not _named.has(n):
			_named[n] = Crafting.Recipe.new()
			_named[n].id = StringName(n)
		out.append(_named[n])
	return out


var _named: Dictionary[String, Crafting.Recipe] = {}


func _check_in_place() -> void:
	for row: Array in [
			["a b c", "a b c", "b", "a b c", "nothing new"],
			["a b c", "x a b y c z", "b", "a b x y c z", "what would push it down goes under it"],
			["a b c", "x y a b c", "c", "a b c x y", "in their order"],
			["a b c", "x a y b c", "c", "a b c x y", "from two places too"],
			["a b c", "x x2 a y b c", "c", "a b c x x2 y", "and a pair and one"],
			["a b c", "a x b y c", "a", "a x b y c", "what comes under it stands where it would"],
			["a b c", "x b c", "b", "b x c", "one gone, one come"],
			["a b c", "x a c", "b", "x a c", "the pressed one gone: as it would be"]]:
		var before: String = row[0]
		var now: String = row[1]
		var at: String = row[2]
		var got: Array[Crafting.Recipe] = Crafting.in_place(_rows(before), _rows(now), _rows(at)[0])
		check_eq(" ".join(_ids(got)), row[3], "%s" % row[4])


func _panel(inv: Inventory, class_id: String, rows: FreshRows, kind: StringName = Crafting.ANVIL) -> CraftingPanel:
	var view: SubViewport = SubViewport.new()
	view.size = VIEW
	add_node(view)
	var panel: CraftingPanel = CraftingPanel.new()
	view.add_child(panel)
	panel.fresh = rows
	_open(panel, inv, class_id, kind)
	return panel


func _open(panel: CraftingPanel, inv: Inventory, class_id: String, kind: StringName = Crafting.ANVIL) -> void:
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = kind
	panel.open_for(at, inv, class_id)


## Where the frame is as he opens the anvil: on what takes him on, trip after trip (his weapon, the armour, the hat, the next tool), whatever iron is left over and
## whether the rows are new to him or not. Never on gear no better than what he has with him, worn or in the bag, nor on another's weapon.
func _check_frame() -> void:
	for class_id: String in Config.CLASS_WEAPONS:
		var own: StringName = Combat.class_weapon(class_id)
		for left: int in [0, 3]:
			for known: bool in [false, true]:  # the rows are new, or he was away and nothing is
				var what: String = "%s, %d iron left, %s" % [class_id, left, "known" if known else "new"]
				var inv: Inventory = _geared(class_id, "_t1", left)
				var rows: FreshRows = FreshRows.new()
				rows.look(inv, class_id)
				for id: StringName in [Vow.silver(class_id), &"armor_t2", &"hat_t2", &"axe_t2" if own == &"pickaxe" else &"pickaxe_t2"] as Array[StringName]:
					if known:
						rows = FreshRows.new()
						rows.look(inv, class_id)
					inv.add(&"ore_silver", 2 if id == &"hat_t2" else 4)
					inv.add(&"planks", 1)
					rows.look(inv, class_id)
					var panel: CraftingPanel = _panel(inv, class_id, rows)
					check(panel.selected_recipe().id == id and panel.in_view(panel.selected), "%s: on the %s (%s)" % [what, id, panel.selected_recipe().id])
					panel.close()
					check(Crafting.craft(Crafting.recipe(id), class_id, inv).ok(), "%s: made the %s" % [what, id])
					panel.get_parent().queue_free()  # what he made lies in the bag, not worn
				inv.add(&"ore_silver", 4)
				var all: CraftingPanel = _panel(inv, class_id, rows)
				if own != &"pickaxe":
					check_eq(all.selected_recipe().id, &"axe_t2", "%s: nothing of it again" % what)
					inv.add(&"axe_t2", 1)
					_open(all, inv, class_id)
				check_eq(all.selected_recipe().id, &"ingot_silver" if left == 0 else &"relic_bench", "%s: all of it there: the first row that is no gear" % what)
				inv.remove(SessionHost.slot_with(inv, &"ore_silver"), inv.count_of(&"ore_silver"))
				inv.add(&"ingot_silver", 4)
				_open(all, inv, class_id)
				check(all._turn(all.selected_recipe()) < CraftingPanel.TURNS, "%s: bars alone: on no spare (%s)" % [what, all.selected_recipe().id])
				for s: ItemStack in inv.slots:
					if s != null and s.id == Vow.silver(class_id):
						s.durability = 0
				_open(all, inv, class_id)
				check_eq(all.selected_recipe().id, StringName("repair_%s" % Vow.silver(class_id)), "%s: broken: its repair, on top" % what)
				all.get_parent().queue_free()
	for class_id: String in Config.CLASS_WEAPONS:  # from the first day's things straight to silver, iron left over: not the iron one first
		var first: Inventory = _geared(class_id, "", 3)
		first.note_seen(&"ore_silver")
		first.add(&"ingot_silver", 4)
		var its: CraftingPanel = _panel(first, class_id, FreshRows.new())
		check_eq(its.selected_recipe().id, Vow.silver(class_id), "%s: the better of two he may make" % class_id)
		its.get_parent().queue_free()
	var kept: Inventory = _geared("archer", "_t1", 0)
	kept.note_seen(&"ore_silver")
	kept.add(&"sword_t1", 1)
	kept.add(&"ingot_silver", 4)
	var bow: CraftingPanel = _panel(kept, "archer", FreshRows.new())
	check_eq(bow.selected_recipe().id, &"bow_t2", "another's weapon in the bag says nothing of his own")
	var sickle: Crafting.Recipe = Crafting.recipe(&"sickle_t2")
	check(bow._turn(sickle) == CraftingPanel.TURNS and bow._turn(Crafting.recipe(&"sword_t2")) == CraftingPanel.TURNS, "a sickle that reaps the same, and the paladin's sword")
	bow.class_id = "herbalist"
	check_eq(bow._turn(sickle), 0, "the herbalist's weapon")


## While a talent may be cut in and is not (Main.talent_to_cut), its rows are in view under their piece as he opens the anvil, the first time and after, and the
## frame on none of them, nor on a spare. What is to be mended comes first.
func _check_talent_to_cut() -> void:
	for class_id: String in Config.CLASS_WEAPONS:
		for left: int in [0, 3]:
			for kind: StringName in Talents.KINDS:
				for silver: int in [2, 4]:
					var what: String = "%s, %s, %d iron, %d silver" % [class_id, kind, left, silver]
					var inv: Inventory = _geared(class_id, "_t2", left)
					inv.add(&"axe_t2", 1)
					inv.add(&"crystal_fire", 2)
					inv.add(&"ingot_silver", silver)
					var talents: Talents = Talents.new()
					talents.felled[kind] = Config.TALENT_ELITES
					var panel: CraftingPanel = _panel(inv, class_id, FreshRows.new())
					panel.talents = talents
					panel.cut = Main.talent_to_cut(inv, talents, class_id)
					check_eq(panel.cut, kind, "%s: setup: it may be cut" % what)
					_open(panel, inv, class_id)
					var its: Array[int] = []
					for i: int in panel.recipes.size():
						if Talents.kind_of(panel.recipes[i].rune) == kind:
							its.append(i)
					check(its.size() == 2 and panel.in_view(its[0] - 1) and its.all(panel.in_view), "%s: both in view, and their piece (%s from %d)" % [what, its, panel.first])
					check(not its.has(panel.selected) and panel.in_view(panel.selected) and panel._turn(panel.selected_recipe()) < CraftingPanel.TURNS,
						"%s: the frame is on neither, nor on a spare (%s)" % [what, panel.selected_recipe().id])
					inv.slots[0].durability = 1
					_open(panel, inv, class_id)
					check(panel.first == 0 and panel.selected_recipe().is_repair(), "%s: a worn weapon: its repair first" % what)
					panel.get_parent().queue_free()


## A bag with a set of `tier` in it, the armour worn, and `left` of each iron and copper bar.
func _geared(class_id: String, tier: String, left: int) -> Inventory:
	var inv: Inventory = _bag()
	var own: String = String(Combat.class_weapon(class_id))
	inv.add(StringName(own + tier), 1)
	if own != "pickaxe":
		inv.add(StringName("pickaxe" + tier), 1)
	inv.add(&"axe", 1)
	if own != "sickle":
		inv.add(&"sickle", 1)
	if not tier.is_empty():
		inv.wear(ItemStack.new(StringName("armor" + tier), 1, 0))
		inv.wear(ItemStack.new(StringName("hat" + tier), 1, 0))
	inv.add(&"planks", 4)
	if left > 0:
		inv.add(&"ingot_iron", left)
		inv.add(&"ingot_copper", left)
	return inv


## The first silver bar (and the first iron one) pressed again and again in one place makes bars, whatever rows come in meanwhile (a friend's hides; the
## bar's own stand there from its ore on: Crafting.knows).
func _check_second_click() -> void:
	for class_id: String in Config.CLASS_WEAPONS:
		for ore: StringName in [&"ore_silver", &"ore_iron"] as Array[StringName]:
			var inv: Inventory = _bag() if ore == &"ore_silver" else Inventory.new()
			var bar: StringName = &"ingot_silver" if ore == &"ore_silver" else &"ingot_iron"
			inv.add(ore, 3)
			for id: StringName in [&"planks", &"ingot_copper"] as Array[StringName]:
				inv.add(id, 8)  # enough for what stands over it
			var rows: FreshRows = FreshRows.new()
			rows.look(inv, class_id)
			var panel: CraftingPanel = _panel(inv, class_id, rows)
			var made: Array[StringName] = []
			panel.craft_requested.connect(func(i: int) -> void:
				var r: Crafting.Recipe = panel.recipes[i]
				made.append(r.id)
				check(Crafting.craft(r, class_id, inv).ok(), "setup: made")
				for id: StringName in [&"hide_fine", &"rare_essence"] as Array[StringName]:
					inv.note_seen(id)
				panel.refresh())
			var i: int = panel.recipes.find(Crafting.recipe(bar))
			var point: Vector2 = Vector2(panel.row_rect(i).get_center())
			var had: int = panel.recipes.size()
			for n: int in 3:
				panel.click_at(point)
			check_eq(made, [bar, bar, bar] as Array[StringName], "%s, %s: three clicks in one place" % [class_id, bar])
			check(panel.recipes.size() > had and panel.row_at(point) == panel.selected, "%s, %s: with rows come in, and the frame under the pointer" % [class_id, bar])
			check_eq(panel._rests, Vector2.INF, "setup: a click there makes it")
			panel.recipes.insert(0, Crafting.Recipe.new())  # a row over it that is gone the next time
			panel.selected += 1
			panel.refresh()
			check(panel.selected_recipe() == Crafting.recipe(bar) and panel._rests == panel.get_local_mouse_position(), "it moved up from under the pointer: a click there frames what is there now, first")
			panel.close()


## Till when they are marked, and that the window shows them.
func _check_marks() -> void:
	for class_id: String in Config.CLASS_WEAPONS:
		var inv: Inventory = _bag()
		var rows: FreshRows = FreshRows.new()
		rows.look(inv, class_id)
		var panel: CraftingPanel = _panel(inv, class_id, rows)
		check(panel.recipes.filter(rows.has).is_empty(), class_id + ": as he knows it")
		inv.add(&"ore_silver", 2)
		panel.refresh()
		panel.came(rows.look(inv, class_id))
		var n: int = rows.count(Crafting.ANVIL)
		var seen: int = 0
		for i: int in panel.recipes.size():
			if panel.in_view(i) and rows.has(panel.recipes[i]):
				seen += 1
		check(n >= 4 and seen < n and panel.recipes.size() > panel.fit(), "%s: setup: %d new, %d of them in view" % [class_id, n, seen])
		check(panel.more_words()[1].ends_with(NamesKo.new_recipes(n - seen)), "%s: the line under the rows says how many more (%s)" % [class_id, panel.more_words()])
		var glows: int = panel._glows.size()
		for t: int in CraftingPanel.NEW_GLOW_TICKS:
			panel.cool_rows()
		check(glows == n and panel._glows.is_empty() and rows.count(Crafting.ANVIL) == n, class_id + ": they glow as they come, and are marked after that")
		panel.close()
		check_eq(rows.count(Crafting.ANVIL), n - seen, class_id + ": closed: those he had in view are new no more")
		inv.slots.fill(null)  # nothing there is anything for: the frame alone would leave the list at its top
		_open(panel, inv, class_id)
		var left: Array[Crafting.Recipe] = panel.recipes.filter(rows.has)
		check(left.size() == n - seen and left.all(func(r: Crafting.Recipe) -> bool: return panel.in_view(panel.recipes.find(r))), class_id + ": opened again, the rest are in view")
		check(panel.in_view(panel.selected), class_id + ": and so is the frame")
		panel.close()
		check_eq(rows.count(Crafting.ANVIL), 0, class_id + ": then none is")
		_open(panel, inv, class_id)
		check(panel.first == 0 or panel.selected >= panel.fit(), class_id + ": and it opens as ever")
		panel.close()


func _check_words() -> void:
	check_eq(NamesKo.station_prompt(Crafting.ANVIL, 2, 5), NamesKo.item(&"anvil") + " · 새 제작법 5", "the prompt says what is new before what is to be mended")
	check_eq(NamesKo.station_prompt(Crafting.WORKBENCH, 2, 0), NamesKo.station_prompt(Crafting.WORKBENCH), "and nothing where nothing is")
	var inv: Inventory = _bag([&"ore_silver", &"ingot_silver", &"hide_fine", &"rare_essence"] as Array[StringName])
	var rows: FreshRows = FreshRows.new()
	var before: Inventory = Inventory.new()
	before.note_seen(&"log")
	rows.look(before, "paladin")
	rows.meet(Crafting.ANVIL)
	for id: StringName in inv.seen:
		before.note_seen(id)
	rows.look(before, "paladin")
	var panel: CraftingPanel = _panel(before, "paladin", rows)
	for to: int in panel.recipes.size() - panel.fit() + 1:
		panel.first = to
		var words: PackedStringArray = panel.more_words()
		check(UiText.width(words[0]) + UiText.width(words[1]) + CraftingPanel.HEAD_GAP <= panel.panel_rect().size.x - 2 * CraftingPanel.PAD, "rolled by %d: both ends of the line have room (%s)" % [to, words])
		check((words[0].is_empty()) == (to == 0) and words[1].is_empty() == (to == panel.recipes.size() - panel.fit()), "rolled by %d: each says what is past its end" % to)
