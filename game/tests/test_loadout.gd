extends "res://tests/base_test.gd"
## docs/design/gear.md "늘 챙기던 만큼" (Loadout, Main.chest_stow with nothing to put away): what counts, what he takes along by his last trips, what comes out
## of the chests and into which slot, nothing made or lost; the chest's key and header; the file; what the stations say of it (CraftingPanel.lacks).

const LIT: Vector2i = Vector2i(63, 51)
const HEAL: StringName = &"potion_healing"
const TORCH: StringName = &"torch"
const WATER: StringName = &"holy_water"
const COMMON: int = ItemDB.Grade.COMMON
const FINE: int = ItemDB.Grade.FINE


func run() -> Array[String]:
	_check_counts()
	_check_wanted()
	_check_out_of()
	_check_fill()
	_check_words()
	_check_file()
	_check_stations()
	await _check_bench()
	await _check_main()
	await _check_asked()
	return failures


static func some(id: StringName, count: int, grade: int = -1) -> ItemStack:
	return ItemStack.new(id, count, ItemDB.normalize_grade(id, grade))


static func bag_of(slots: Dictionary[int, ItemStack]) -> Inventory:
	var inv: Inventory = Inventory.new()
	for i: int in slots:
		inv.slots[i] = slots[i]
	return inv


## A loadout of trips with so many potions (0: with a torch alone).
static func after(potions: Array[int]) -> Loadout:
	var out: Loadout = Loadout.new()
	for n: int in potions:
		out.went_down(bag_of({0: some(TORCH, 1), 1: some(HEAL, n) if n > 0 else null}))
	return out


func _check_counts() -> void:
	for id: StringName in [HEAL, &"potion_buff", &"potion_poison", WATER, TORCH, &"snare", &"mushroom_soup"] as Array[StringName]:
		check(Loadout.counts(id), "%s is used up down there" % id)
	for id: StringName in ItemDB.ids():
		var def: ItemDB.ItemDef = ItemDB.get_def(id)
		if def.durability > 0 or def.kind in [ItemDB.Kind.TOOL, ItemDB.Kind.MATERIAL, ItemDB.Kind.GATHERABLE, ItemDB.Kind.SEED, ItemDB.Kind.ARMOR, ItemDB.Kind.BUILD,
				ItemDB.Kind.MONEY, ItemDB.Kind.RELIC] or id == &"meat":
			check(not Loadout.counts(id), "%s is not" % id)
	check(not Loadout.counts(&"an_item_of_later"), "nor what this build has no item for")


func _check_wanted() -> void:
	for row: Array in [[[4], 4], [[4, 1], 4], [[1, 4], 4], [[3, 3, 8], 3], [[8, 3, 3], 3], [[3, 3, 0], 3], [[0, 3, 3], 3], [[3, 0, 0], 0], [[3, 5, 5], 5], [[9, 9, 9, 2, 2], 2]] as Array[Array]:
		var had: Array[int] = []
		var trips: Array = row[0]
		had.assign(trips)
		check_eq(after(had).wanted().get(HEAL, 0), row[1], "had %s, the last one last" % [had])
	var l: Loadout = Loadout.new()
	l.went_down(bag_of({0: some(&"stone_a", 5), 3: some(&"sword_t1", 1)}))
	check(l.trips.is_empty() and l.wanted().is_empty(), "down with nothing of it: no trip to go by")
	l.went_down(bag_of({2: some(HEAL, 3, COMMON), 9: some(HEAL, 2, FINE), 10: some(TORCH, 7)}))
	check_eq(l.wanted(), {HEAL: 5, TORCH: 7} as Dictionary[StringName, int], "every grade of it together")
	check(l.slot_of(HEAL) == 2 and l.slot_of(TORCH) == Loadout.NO_SLOT and l.slot_of(WATER) == Loadout.NO_SLOT, "where in the hotbar it was")
	var other: Loadout = l.copy()
	other.went_down(bag_of({0: some(WATER, 1)}))
	check(l.trips.size() == 1 and other.trips.size() == 2 and other.slot_of(HEAL) == 2, "a copy is its own")


## Loadout.out_of: the healing potion he takes along as a rule, when he has none at all.
func _check_out_of() -> void:
	var none: Inventory = bag_of({3: some(&"stone_a", 5)})
	var with: Inventory = bag_of({2: some(HEAL, 3, COMMON), 10: some(TORCH, 7), 11: some(&"potion_buff", 1, COMMON)})
	var l: Loadout = Loadout.new()
	check_eq(l.out_of(none), &"", "never went down: nothing is known of him")
	l.went_down(with)
	check_eq([l.out_of(none), l.out_of(bag_of({20: some(HEAL, 1, FINE)})), l.out_of(bag_of({1: some(&"potion_buff", 4, COMMON)}))], [HEAL, &"", HEAL], "none; one left, of any grade; another potion heals nobody")
	for i: int in 2:
		l.went_down(bag_of({10: some(TORCH, 7)}))
	check_eq(l.out_of(none), &"", "twice of three times without: he takes none along")
	l = Loadout.new()
	l.went_down(bag_of({10: some(TORCH, 7), 11: some(&"potion_buff", 1, COMMON)}))
	check_eq(l.out_of(none), &"", "torches and the like are not told of")


## All of `inv` and `chests` of what counts, by item and grade: what fill may not alter.
static func all_told(inv: Inventory, chests: Array[WorldData.Chest]) -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	var all: Array[ItemStack] = inv.slots.duplicate()
	for c: WorldData.Chest in chests:
		all.append_array(c.slots)
	for s: ItemStack in all:
		if s != null:
			var key: String = "%s %d" % [s.id, s.grade]
			out[key] = out.get(key, 0) + s.count
	return out


func _check_fill() -> void:
	var l: Loadout = Loadout.new()
	l.went_down(bag_of({2: some(HEAL, 5, COMMON), 4: some(TORCH, 6), 5: some(WATER, 2), 12: some(&"potion_buff", 1, COMMON)}))
	var near: WorldData.Chest = WorldData.Chest.new(Config.CHEST_SLOTS)
	var next: WorldData.Chest = WorldData.Chest.new(Config.CHEST_SLOTS)
	near.slots[0] = some(HEAL, 9, FINE)
	near.slots[1] = some(HEAL, 1, COMMON)
	near.slots[2] = some(&"ingot_iron", 9)
	next.slots[3] = some(HEAL, 1, COMMON)
	next.slots[4] = some(TORCH, 40)
	var chests: Array[WorldData.Chest] = [near, next]
	# One common potion left on him, his torches gone and a sword where they were.
	var inv: Inventory = bag_of({2: some(HEAL, 1, COMMON), 4: some(&"sword_t1", 1), 8: some(&"stone_a", 3)})
	var was: Dictionary[String, int] = all_told(inv, chests)
	check_eq(l.short_of(inv), {HEAL: 4, TORCH: 6, WATER: 2, &"potion_buff": 1} as Dictionary[StringName, int], "what he is short of")
	check(l.can_fill(inv, chests) and not l.can_fill(inv, []) and all_told(inv, chests) == was, "a look moves nothing")
	var m: Loadout.Filled = l.fill(inv, chests)
	check_eq(m.items, {HEAL: 4, TORCH: 6} as Dictionary[StringName, int], "what came out")
	check(m.short == ({WATER: 2, &"potion_buff": 1} as Dictionary[StringName, int]) and not m.full, "what is in neither chest: short of it still (%s)" % m.short)
	check(inv.slots[2].count == 3 and inv.slots[2].grade == COMMON and near.slots[1] == null and next.slots[3] == null and near.slots[0].count == 7, "the grade he had first, from both, then the other")
	check(inv.slots[4].id == &"sword_t1" and inv.count_of(TORCH) == 6 and next.slots[4].count == 34, "a slot with something else in it is left alone")
	check_eq(all_told(inv, chests), was, "nothing made, nothing lost")
	check(not l.can_fill(inv, chests) and l.fill(inv, chests).items.is_empty(), "again: nothing more")
	# None left on him: the better grade first, into the slot it had.
	near.slots[1] = some(HEAL, 9, COMMON)
	inv = bag_of({0: null})
	m = l.fill(inv, chests)
	check(inv.slots[2] != null and inv.slots[2].id == HEAL and inv.slots[2].grade == FINE and inv.slots[2].count == 5 and inv.slots[4].id == TORCH and inv.slots[4].count == 6, "each back in its place (%s)" % inv.describe())
	check(inv.has_seen(HEAL) and near.slots[1].count == 9, "and had")
	# He has more than ever: nothing goes back.
	inv = bag_of({2: some(HEAL, 8, FINE)})
	check(not l.short_of(inv).has(HEAL), "more on him: short of none")
	# A bag with no room but in a stack.
	inv = Inventory.new()
	for i: int in inv.size():
		inv.slots[i] = some(&"sword", 1)
	check(not l.can_fill(inv, chests) and l.fill(inv, chests).items.is_empty(), "no room: nothing")
	inv.slots[0] = some(HEAL, Config.STACK_POTION - 1, FINE)
	var big: Loadout = Loadout.new()
	big.went_down(bag_of({0: some(HEAL, 10, FINE), 1: some(HEAL, 4, FINE)}))
	near.slots[0] = some(HEAL, 7, FINE)
	near.slots[1] = null
	m = big.fill(inv, chests)
	check(m.items == ({HEAL: 1} as Dictionary[StringName, int]) and m.full and m.short == ({HEAL: 4} as Dictionary[StringName, int]) and near.slots[0].count == 6, "room for one: one, and the rest stays there (%s, %s)" % [m.items, m.short])


func _check_words() -> void:
	var room: int = Hud.note_room(Vector2i(480, 270))
	var names: Array[StringName] = []
	for id: StringName in ItemDB.ids():
		if Loadout.counts(id):
			names.append(id)
	names.sort_custom(func(a: StringName, b: StringName) -> bool: return UiText.width(NamesKo.item(a)) > UiText.width(NamesKo.item(b)))
	var m: Loadout.Filled = Loadout.Filled.new()
	for i: int in names.size():
		m.items[names[i]] = 20
	for short: int in [0, 1, names.size()]:
		for full: bool in [false, true]:
			m.short.clear()
			for i: int in short:
				m.short[names[i]] = 20
			m.full = full
			check(UiText.width(NamesKo.filled(m)) <= room, "'%s' (%d of %d px)" % [NamesKo.filled(m), UiText.width(NamesKo.filled(m)), room])
	check(UiText.width(NamesKo.short_still(m.short)) <= room, "'%s'" % NamesKo.short_still(m.short))
	m.items = {HEAL: 3, TORCH: 5, WATER: 1}
	m.short = {}
	m.full = false
	check_eq(NamesKo.filled(m), "채움: %s 3 · %s 5 외 1가지" % [NamesKo.item(HEAL), NamesKo.item(TORCH)], "what came out")
	m.items = {HEAL: 3}
	m.short = {WATER: 2}
	check_eq(NamesKo.filled(m), "채움: %s 3 · 모자람: %s 2" % [NamesKo.item(HEAL), NamesKo.item(WATER)], "and what is short")


func _check_file() -> void:
	var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
	c.name = "abc"
	c.class_id = "paladin"
	check(not CharacterSave.encode(c).get_string_from_ascii().contains("loadout"), "no trip: no word of it in the file, and one without it reads")
	var plain: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(c))
	check(plain.ok() and plain.fitted.is_empty() and plain.character.loadout.trips.is_empty(), "a file from before: nothing to take along, no note")
	c.loadout = after([3, 2])
	c.loadout.trips[1][&"an_item_of_later"] = Vector2i(4, 1)
	var bytes: PackedByteArray = CharacterSave.encode(c)
	var r: CharacterSave.Result = CharacterSave.read(bytes)
	check(r.ok() and r.fitted.is_empty() and r.character.loadout.trips == c.loadout.trips and not r.character.kept.has("loadout"), "written and read back whole (%s, %s: %s)" % [r.error, r.fitted,
		r.character.loadout.trips if r.ok() else []])
	check(r.character.loadout.short_of(Inventory.new()) == ({TORCH: 1, HEAL: 3} as Dictionary[StringName, int]), "a later build's item is kept and never missed (%s)" % r.character.loadout.short_of(
		Inventory.new()))
	for bad: Variant in ["x", 3, [3], [{}], [{"A B": [1, 0]}], [{"torch": 3}], [{"torch": [0, 1]}], [{"torch": [2.5, 1]}], [{"torch": [2, 99]}], [{"torch": [100000, 1]}]]:
		var root: Dictionary = JSON.parse_string(bytes.get_string_from_ascii())
		root["loadout"] = bad
		r = CharacterSave.read(JSON.stringify(root).to_ascii_buffer())
		check(r.ok() and r.character.loadout.trips.is_empty() and r.fitted.size() == 1, "%s: none, a note, no refusal (%s)" % [str(bad).left(60), r.fitted])
	var many: Dictionary = JSON.parse_string(bytes.get_string_from_ascii())
	many["loadout"] = [{"torch": [1, 0]}, {"torch": [2, 0]}, {"torch": [3, 0]}, {"torch": [4, 0]}]
	r = CharacterSave.read(JSON.stringify(many).to_ascii_buffer())
	check(r.ok() and r.character.loadout.trips.size() == Loadout.TRIPS and r.character.loadout.wanted()[TORCH] == 2, "no more than the last three")


const ROAST: StringName = &"roast_meat"
const STEW: StringName = &"pot_stew"
const SNARE: StringName = &"snare"


## The bag of someone who has seen all there is, with `kit` and then, as far as there is room, `of` of each thing station `at` takes.
static func maker(at: StringName, of: int, kit: Dictionary[StringName, int] = {}) -> Inventory:
	var inv: Inventory = Inventory.new()
	for id: StringName in kit:
		inv.add(id, kit[id])
	for r: Crafting.Recipe in Crafting.recipes():
		for i: Crafting.Ingredient in r.inputs:
			for id: StringName in i.items():
				inv.note_seen(id)
				if of > 0 and r.station == at and inv.count_of(id) == 0 and not Loadout.counts(id) and ItemDB.get_def(id).durability == 0:
					inv.add(id, of, ItemDB.normalize_grade(id, -1))
	return inv


func opened(at: StringName, inv: Inventory, cls: String, l: Loadout, chests: Array[WorldData.Chest] = []) -> CraftingPanel:
	var station: Crafting.StationAt = Crafting.StationAt.new()
	station.kind = at
	station.rect = Rect2i(10, 10, 1, 1)
	var p: CraftingPanel = CraftingPanel.new()
	add_node(p)
	p.talents = Talents.new()
	p.loadout = l
	p.chests = chests
	p.open_for(station, inv, cls)
	return p


static func ids_of(p: CraftingPanel) -> Array:
	return p.recipes.map(func(r: Crafting.Recipe) -> StringName: return r.id)


## Where things are made: a row says how many are missing of what he takes along, its card of how many; at the workbench those rows are on top till it closes.
func _check_stations() -> void:
	var l: Loadout = Loadout.new()
	l.went_down(bag_of({0: some(HEAL, 5, COMMON), 1: some(ROAST, 4), 2: some(STEW, 2), 3: some(TORCH, 12), 4: some(SNARE, 3), 5: some(&"potion_poison", 1, COMMON), 9: some(&"dust_fire", 2)}))
	var stations: Array[StringName] = [Crafting.WORKBENCH, Crafting.ALCHEMY, Crafting.RELIC, Crafting.CIRCLE, Crafting.ANVIL]
	for cls: String in Config.CLASS_WEAPONS:
		for at: StringName in stations:
			var label: String = "%s at the %s" % [cls, at]
			var plain: CraftingPanel = opened(at, maker(at, 9), cls, Loadout.new())
			var one: CraftingPanel = opened(at, maker(at, 9), cls, l)
			var none: CraftingPanel = opened(at, maker(at, 9, l.wanted()), cls, l)
			for p: CraftingPanel in [plain, none] as Array[CraftingPanel]:
				check(p.tops.is_empty() and p.recipes.all(func(r: Crafting.Recipe) -> bool: return p.lacks(r) == 0), label + ": nothing known, or all of it on him: nothing is said")
				check(p.rule_rect().size == Vector2i.ZERO and p.panel_rect() == plain.panel_rect() and ids_of(p) == ids_of(plain), label + ": and the window is as ever")
			for r: Crafting.Recipe in one.recipes:
				check_eq(one.lacks(r), l.wanted().get(r.output, 0) if r.allows(cls) else 0, "%s: %s, none on him" % [label, r.id])
			var up: Array = ids_of(plain).filter(func(id: StringName) -> bool: return one.lacks(Crafting.recipe(id)) > 0) if at == Crafting.WORKBENCH else []
			check(at != Crafting.WORKBENCH or up == ([SNARE, ROAST, STEW] if cls == Config.HUNTER_CLASS else [ROAST, STEW]), "%s: whose these are (%s)" % [label, up])
			check_eq(ids_of(one), up + ids_of(plain).filter(func(id: StringName) -> bool: return not up.has(id)), label + ": on top at the workbench alone, the rest as ever")
			for p: CraftingPanel in [plain, one, none] as Array[CraftingPanel]:
				p.free()
	_check_said(l)
	_check_in_place(l)


## The numbers: every grade of it, on him and in the chests beside the station, off what he takes along.
func _check_said(l: Loadout) -> void:
	var inv: Inventory = maker(Crafting.ALCHEMY, 9, {HEAL: 1})
	var chest: WorldData.Chest = WorldData.Chest.new()
	chest.slots[3] = some(HEAL, 2, COMMON)
	chest.slots[7] = some(HEAL, 1, FINE)
	var p: CraftingPanel = opened(Crafting.ALCHEMY, inv, "herbalist", l, [chest] as Array[WorldData.Chest])
	var both: Array = p.recipes.filter(func(r: Crafting.Recipe) -> bool: return r.output == HEAL)
	check(both.size() == 2 and both.all(func(r: Crafting.Recipe) -> bool: return p.lacks(r) == 1), "one on him, three beside the table: one of five, in both its rows")
	chest.slots[7].count = 2
	check(both.all(func(r: Crafting.Recipe) -> bool: return p.lacks(r) == 0), "and it is read as it is now")
	check_eq(l.short_of(inv).get(HEAL, 0), 4, "what the chest's key brings is short of him alone")
	p.free()
	var pinned: Crafting.Recipe = Crafting.recipe(STEW)
	for cls: String in Config.CLASS_WEAPONS:
		for of: int in [0, 1, 9] as Array[int]:
			for at: StringName in [Crafting.WORKBENCH, Crafting.ALCHEMY, Crafting.RELIC, Crafting.CIRCLE] as Array[StringName]:
				var q: CraftingPanel = opened(at, maker(at, of), cls, l)
				q.whence = Whence.new()
				q.whence.class_id = cls
				for i: int in q.recipes.size():
					q.selected = i
					var r: Crafting.Recipe = q.recipes[i]
					for pad: bool in [false, true]:
						for pin: Crafting.Recipe in [null, pinned] as Array[Crafting.Recipe]:
							var was: bool = Pad.on
							Pad.on = pad
							q.pinned = pin
							var c: InfoCard.Content = q.card()
							Pad.on = was
							var rows: Array[Array] = InfoCard.rows_of(c)
							var want: int = l.wanted().get(r.output, 0)
							var says: String = NamesKo.takes_along(want, q.lacks(r))
							var said: int = rows.filter(func(row: Array) -> bool: return row.size() == 1 and row[0][1] == says).size()
							check(said == (1 if q.lacks(r) > 0 else 0), "%s, %d of each, %s: how many he takes along, on one line (%s)" % [cls, of, r.id, rows])
							check(q.lacks(r) == 0 or InfoCard.height_of(c, rows.size()) <= InfoCard.BESIDE_MAX_H, "%s, %d of each, %s: the card is no taller (%s)" % [cls, of, r.id, rows])
				q.free()
	check(UiText.width(NamesKo.takes_along(Loadout.MOST, Loadout.MOST - 1)) <= InfoCard.row_width(), "at its most on one line too")


## As he makes them nothing moves: neither the rows, done or not, nor the window's edge.
func _check_in_place(l: Loadout) -> void:
	var inv: Inventory = maker(Crafting.WORKBENCH, 9, {ROAST: 1, &"meat": 20, &"wild_healing": 20})
	var p: CraftingPanel = opened(Crafting.WORKBENCH, inv, "paladin", l)
	var ids: Array = ids_of(p)
	var edge: Rect2i = p.panel_rect()
	var roast: Crafting.Recipe = Crafting.recipe(ROAST)
	check(p.selected_recipe() == roast and p.lacks(roast) == 3, "it opens on the first of them")
	check(p.rule_rect().position.y == p.row_rect(1).end.y, "a line under the two")
	for left: int in [2, 1, 0, 0] as Array[int]:
		check(Crafting.craft(roast, "paladin", inv).ok(), "setup: roasted")
		p.refresh()
		check(p.lacks(roast) == left and ids_of(p) == ids and p.selected == 0 and p.panel_rect() == edge, "%d short: all in its place (%s)" % [left, p.panel_rect()])
	p.close()
	p.open_for(p.station if p.station != null else _bench_at(), inv, "paladin")
	check(p.recipes[0].id == STEW and p.recipes.find(roast) > 1, "the next time the other alone (%s)" % [ids_of(p)])
	p.free()
	var many: Loadout = Loadout.new()
	many.went_down(bag_of({0: some(ROAST, 11)}))
	inv = maker(Crafting.WORKBENCH, 9, {ROAST: 1})
	p = opened(Crafting.WORKBENCH, inv, "paladin", many)
	edge = p.panel_rect()
	for more: int in [1, 9] as Array[int]:
		inv.add(ROAST, more)
		p.refresh()
		check(p.panel_rect() == edge, "%d short of ten: no narrower while it is open" % p.lacks(roast))
	p.open_for(_bench_at(), inv, "paladin")
	var now: Rect2i = p.panel_rect()
	p.loadout = Loadout.new()
	p.open_for(_bench_at(), inv, "paladin")
	check(now == p.panel_rect() and now.size.x < edge.size.x, "and the next time as ever")
	p.free()


static func _bench_at() -> Crafting.StationAt:
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.WORKBENCH
	at.rect = Rect2i(10, 10, 1, 1)
	return at


## The same in the game, with a controller and without: Main gives the window what he takes along, and what the chest beside the bench has is counted.
func _check_bench() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	var p: Player = main.player
	p.local_input = false
	for map: int in main.arenas:
		main.arenas[map].spawning = false
	var data: WorldData = main.world.data
	var bench: Rect2i = Rect2i(LIT + Vector2i(-1, -1), Config.WORKBENCH_FOOTPRINT)
	data.put_placeable(bench, WorldData.PLACEABLE_WORKBENCH)
	var beside: Vector2i = bench.position - Vector2i(Config.CHEST_FOOTPRINT.x, 0)
	data.put_placeable(Rect2i(beside, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	data.chest_at(beside).slots[0] = some(ROAST, 1)
	p.teleport(Arena.spawn_feet(LIT))
	p.inventory.clear()
	for id: StringName in [&"meat", &"wild_healing"] as Array[StringName]:
		p.inventory.add(id, 9, ItemDB.normalize_grade(id, -1))
	p.inventory.add(&"planks", 9)
	main.hud.chest.loadout.went_down(bag_of({4: some(ROAST, 3)}))
	var at: Crafting.StationAt = Crafting.station_of_kind_near(data, p.sim_position, Crafting.WORKBENCH)
	var was: bool = Pad.on
	for pad: bool in [false, true]:
		Pad.on = pad
		main.open_crafting(at)
		var panel: CraftingPanel = main.hud.crafting
		var roast: Crafting.Recipe = Crafting.recipe(ROAST)
		check(panel.selected_recipe() == roast and panel.selected == 0 and panel.lacks(roast) == (1 if pad else 2), "pad %s: framed, on top, with what the chest has off it (%d)" % [pad, panel.lacks(roast)])
		main.craft_row(panel.selected)
		check(panel.lacks(roast) == (0 if pad else 1) and panel.selected == 0 and panel.recipes[0] == roast, "pad %s: made, one fewer, and there still" % pad)
		main.close_crafting()
	Pad.on = was
	main.open_crafting(at)
	check(main.hud.crafting.tops.is_empty(), "all of it there: no row on top")
	main.close_crafting()
	main.queue_free()
	await await_frames(1)


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	var p: Player = main.player
	p.local_input = false
	for map: int in main.arenas:
		main.arenas[map].spawning = false
	var data: WorldData = main.world.data
	data.put_placeable(Rect2i(LIT + Vector2i(-1, 0), Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	var inv: Inventory = p.inventory
	inv.clear()
	inv.slots[1] = some(HEAL, 3, COMMON)
	inv.slots[9] = some(TORCH, 4)
	var panel: ChestPanel = main.hud.chest
	check(panel.loadout.trips.is_empty() and main.travel(Config.MAP_DUNGEON) and panel.loadout.trips.is_empty(), "set down there by a save or a test: no trip")
	main.travel(Config.MAP_SURFACE)
	p.teleport(DungeonGen.arrival_below(SurfaceGen.entrance_rect(data)))
	p.test_aim = Vector2(0, -16)
	p.aim_sector = Aim.Sector.NORTH  # (local_input is off: no tick takes test_aim up)
	for i: int in 2:
		await p.get_tree().physics_frame
	main.pick_up()
	check(main.current_map == Config.MAP_DUNGEON and panel.loadout.wanted() == ({HEAL: 3, TORCH: 4} as Dictionary[StringName, int]), "F on the entrance: what he had then")
	for i: int in 2:
		await p.get_tree().physics_frame
	inv.slots[1].count = 1
	main.pick_up()
	check(main.current_map == Config.MAP_SURFACE and panel.loadout.trips.size() == 1, "up again: no trip")
	p.test_aim = null
	inv.clear()
	inv.slots[8] = some(&"stone_a", 5)
	var feet: Vector2 = Arena.spawn_feet(LIT + Vector2i(0, 1))
	p.teleport(feet)
	main.open_chest(data.footprint_at(LIT))
	if not check(main.chest_open(), "setup: at the chest"):
		return
	panel.chest.slots[0] = some(&"stone_a", 1)
	panel.chest.slots[1] = some(HEAL, 9, COMMON)
	check(not main._fills_now() and panel.told(false) == NamesKo.hint("stow"), "stones to put away: the key does that")
	check_eq(panel.told_colour(), UiText.INK, "and is said brightly")
	main._chest_input(_action(&"drop"))
	check(inv.slots[8] == null and inv.count_of(HEAL) == 0, "one press: the stones in, nothing out")
	check(main._fills_now() and panel.told(true) == NamesKo.hint("fill") and UiText.width(NamesKo.hint("fill")) <= panel.told_room(), "and now the header says the other: '%s', %d of %d px" % [panel.told(true),
		UiText.width(NamesKo.hint("fill")), panel.told_room()])
	check_eq(panel.told_colour(true), UiText.GOLD, "in gold")
	main._chest_input(_action(&"drop"))
	check(inv.count_of(HEAL) == 0, "a second press on its heels: nothing yet")
	main._stowed_ms = Time.get_ticks_msec() - Main.FILL_AFTER_MS
	main._chest_input(_action(&"drop"))
	check(inv.slots[1] != null and inv.slots[1].count == 3 and panel.chest.slots[1].count == 6, "pressed anew: his three potions, where they were")
	check(main.hud._note_texts.has("채움: %s 3 · 모자람: %s 4" % [NamesKo.item(HEAL), NamesKo.item(TORCH)]), "a note says it (%s)" % main.hud._note_texts)
	main.hud._note_texts.clear()
	inv.select(6)
	main.hud.hover_at(Vector2(-9, -9))
	main.chest_stow()
	check(main.hud._note_texts.has("모자람: %s 4" % NamesKo.item(TORCH)) and not main._fills_now(), "no torch in the chest: said so (%s)" % main.hud._note_texts)
	inv.slots[9] = some(TORCH, 4)
	main.chest_stow()
	check(main.hud._note_texts.has(NamesKo.refusal(Loadout.WHY_HAS)), "all of it on him: said so (%s)" % main.hud._note_texts)
	check_eq(panel.told_colour(), UiText.DIM, "nothing goes either way: the header is dim")
	inv.slots[10] = some(&"planks", 4)
	main.chest_stow()
	check(main.hud._note_texts.has(NamesKo.refusal(Storage.WHY_NOTHING_ALIKE)), "materials on him with no like there: that is what he meant")
	inv.slots[1] = null
	inv.slots[9] = null
	for i: int in inv.size():
		if inv.slots[i] == null or i == 10:
			inv.slots[i] = some(&"sword", 1)
	main.chest_stow()
	check(main.hud.refused_now() == NamesKo.refusal(Storage.WHY_FULL) and panel.chest.slots[1].count == 6, "no room for it: said so (%s)" % main.hud._note_texts)
	panel.loadout = Loadout.new()
	main.chest_stow()
	check_eq(main.hud.refused_now(), NamesKo.refusal(Storage.WHY_NOTHING_ALIKE), "never down yet: the key as ever")
	main.close_chest()


## In a session (this machine a guest's, the host's part played here): the key sends one FILL for each thing the chests have, the bag stays as it is till
## the answers, and the note says what truly came.
func _check_asked() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	var p: Player = main.player
	p.local_input = false
	main.set_physics_process(false)
	var data: WorldData = main.world.data
	data.put_placeable(Rect2i(LIT + Vector2i(-1, 0), Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	var inv: Inventory = p.inventory
	var panel: ChestPanel = main.hud.chest
	inv.clear()
	inv.slots[1] = some(HEAL, 3, COMMON)
	inv.slots[9] = some(TORCH, 4)
	inv.slots[2] = some(WATER, 1)
	main.net.role = NetSession.Role.CLIENT
	main._on_local_map_changed(Config.MAP_DUNGEON)
	check(panel.loadout.wanted() == ({HEAL: 3, WATER: 1, TORCH: 4} as Dictionary[StringName, int]), "the host lets him down: what he has then (%s)" % panel.loadout.wanted())
	main._on_local_map_changed(Config.MAP_DUNGEON2)
	main._on_local_map_changed(Config.MAP_SURFACE)
	check(panel.loadout.trips.size() == 1, "on from there and up again: no trip")
	p.teleport(Arena.spawn_feet(LIT + Vector2i(0, 1)))
	main.open_chest(data.footprint_at(LIT))
	if not check(main.chest_open(), "setup: at the chest"):
		return
	# What went in is answered: a press on its heels asks for nothing, one after that does.
	inv.clear()
	inv.slots[inv.hotbar_size] = some(&"stone_a", 5)
	panel.chest.slots[0] = some(HEAL, 9, COMMON)
	panel.chest.slots[2] = some(&"stone_a", 1)
	main._stowed_ms = -Main.FILL_AFTER_MS
	main.chest_stow()
	check(main.net.local_ops.size() == 1 and main.net.local_ops[0].op == NetProtocol.Op.STOW, "stones to put away: that is asked first")
	Storage.stow_at(data, p.sim_position, inv, main.net.local_ops[0].cell, main.net.local_ops[0].count)
	main.net.local_ops.clear()
	main._await_stow()
	main.chest_stow()
	check(main._fills_now() and main.net.local_ops.is_empty(), "the answer is here: a press on its heels takes nothing out")
	main._stowed_ms = Time.get_ticks_msec() - Main.FILL_AFTER_MS
	main.chest_stow()
	check(main.net.local_ops.size() == 1 and main.net.local_ops[0].op == NetProtocol.Op.FILL, "pressed anew: asked")
	main.net.local_ops.clear()
	main._await_fill()
	for case: String in ["all", "part", "none", "lost", "gone"]:
		inv.clear()
		inv.slots[1] = some(HEAL, 1, COMMON)
		panel.chest.slots.fill(null)
		panel.chest.slots[0] = some(HEAL, 9, COMMON)
		panel.chest.slots[1] = some(TORCH, 9)
		main.net.local_ops.clear()
		main.hud._note_texts.clear()
		main.hud._refused = ""
		var had: String = inv.describe()
		check(main._fills_now(), "%s: the header names the key" % case)
		main.chest_stow()
		main.chest_stow()
		var ops: Array[NetProtocol.InputFrame] = main.net.local_ops.duplicate()
		if not check(ops.size() == 2 and inv.describe() == had, "%s: a request for each thing, however often the key is pressed, nothing moved yet" % case):
			return
		check_eq([ops[0].op, ops[0].map, ops[0].cell, ItemDB.id_at(ops[0].item_index), ops[0].count, ops[0].slot], [NetProtocol.Op.FILL, main.current_map, panel.rect.position, HEAL, 3, 1],
			"three potions on him, slot 1: %s" % ops[0].describe_op())
		check_eq([ItemDB.id_at(ops[1].item_index), ops[1].count, ops[1].slot], [TORCH, 4, NetProtocol.NO_SLOT if inv.hotbar_size <= 9 else 9], "four torches: %s" % ops[1].describe_op())
		main._await_fill()
		check(main.hud._note_texts.is_empty() and main._fill_asked.size() == 2, "%s: no word before the answers" % case)
		if case in ["part", "none"]:  # a friend was first
			panel.chest.slots[0] = some(HEAL, 1, COMMON) if case == "part" else null
			panel.chest.slots[1] = null
		if case in ["all", "part", "none"]:
			for f: NetProtocol.InputFrame in ops:
				Loadout.fill_at(data, p.sim_position, inv, f.cell, ItemDB.id_at(f.item_index), f.count, f.slot)
		main.net.local_ops.pop_front()
		main._await_fill()
		check(main.hud._note_texts.is_empty(), "%s: one of them still on its way" % case)
		main.net.local_ops.clear()
		if case == "gone":
			main.net.role = NetSession.Role.OFFLINE
		main._await_fill()
		var texts: Dictionary[String, String] = {"all": "채움: %s 2 외 1가지 · 모자람: %s 1" % [NamesKo.item(HEAL), NamesKo.item(WATER)],
			"part": "채움: %s 1 · 모자람: %s 1 외 2가지" % [NamesKo.item(HEAL), NamesKo.item(HEAL)], "none": NamesKo.short_still(panel.loadout.short_of(inv))}
		if texts.has(case):
			check(main.hud._note_texts.has(texts[case]), "%s: told as it went: '%s' (%s)" % [case, texts[case], main.hud._note_texts])
		check(main._fill_asked.is_empty() and (case != "gone" or main.hud._note_texts.is_empty()), "%s: nothing waits any more (%s)" % [case, main.hud._note_texts])
	main.net.role = NetSession.Role.OFFLINE
	main.net.local_ops.clear()
	main.close_chest()


static func _action(name: StringName) -> InputEventAction:
	var ev: InputEventAction = InputEventAction.new()
	ev.action = name
	ev.pressed = true
	return ev
