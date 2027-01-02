extends "res://tests/base_test.gd"
## Crafting from the chests beside the station (docs/design/gear.md, ○; between machines: test_net_build.gd): which chests count (within Config.CRAFT_CHEST_TILES
## of the station, no wall or shut door between, the nearest first), what is taken from where (the bag all it can, then the chests), that
## nothing is taken when anything refuses, that gear and an altar's relic never come out of a chest, that without chests nothing changes, and in
## main.tscn the panel, its card, the kept recipe and the chest itself. And a Shift+click that makes several at once (Main.craft_many).

const ANVIL_AT: Vector2i = Vector2i(20, 10)

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_near()
	_check_about()
	_check_plan()
	_check_craft()
	_check_bag_only()
	_check_cards()
	_check_many()
	_check_batch()
	await _check_main()
	await _check_main_many()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


static func world_with_anvil() -> WorldData:
	var d: WorldData = WorldData.new(Vector2i(40, 24))
	d.map_id = Config.MAP_DUNGEON
	d.put_placeable(Rect2i(ANVIL_AT, Config.ANVIL_FOOTPRINT), WorldData.PLACEABLE_ANVIL)
	return d


static func anvil(d: WorldData) -> Crafting.StationAt:
	return Crafting.station_of_kind_near(d, Arena.spawn_feet(ANVIL_AT + Vector2i(0, 1)), Crafting.ANVIL)


static func chest(d: WorldData, at: Vector2i) -> WorldData.Chest:
	d.put_placeable(Rect2i(at, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	return d.chest_at(at)


static func box(stacks: Array[ItemStack]) -> WorldData.Chest:
	var c: WorldData.Chest = WorldData.Chest.new()
	for i: int in stacks.size():
		c.slots[i] = stacks[i]
	return c


## Of `chests` those that stand there, without the other stations (Crafting.Beside).
static func _boxes(chests: Array[WorldData.Chest]) -> Array[WorldData.Chest]:
	return chests.filter(func(c: WorldData.Chest) -> bool: return not c is Crafting.Beside)


static func in_chest(c: WorldData.Chest, id: StringName) -> int:
	var n: int = 0
	for s: ItemStack in c.slots:
		n += s.count if s != null and s.id == id else 0
	return n


static func knowing(r: Crafting.Recipe) -> Inventory:
	var inv: Inventory = Inventory.new()
	for i: Crafting.Ingredient in r.inputs:
		for id: StringName in i.items():
			inv.seen[id] = true
	if r.is_repair():
		inv.seen[r.repair] = true
	return inv


## Round an open chest (Storage.stow's order): itself first though another next to it stands before it in the rows, then those in reach; none behind a wall.
func _check_about() -> void:
	var d: WorldData = WorldData.new(Vector2i(40, 24))
	d.map_id = Config.MAP_DUNGEON
	var at: Vector2i = Vector2i(20, 10)
	var before: WorldData.Chest = chest(d, at - Vector2i(Config.CHEST_FOOTPRINT.x + 1, 0))  # chests never touch (WorldData.footprint_at)
	var shut: WorldData.Chest = chest(d, at + Vector2i(0, 4))  # not on the wall's face, where none can stand
	var mine: WorldData.Chest = chest(d, at)
	for x: int in range(at.x - 6, at.x + 9):
		d.set_value(WorldData.Layer.WALL, Vector2i(x, at.y + 2), Walls.pack(Walls.KIND_STONE, 0))
	var most: int = ItemDB.get_def(&"planks").stack_max
	for c: WorldData.Chest in [before, shut, mine] as Array[WorldData.Chest]:
		c.slots.fill(ItemStack.new(&"stone_a", 1, 0))
		c.slots[0] = ItemStack.new(&"planks", most - 3, 0)
	var about: Array[WorldData.Chest] = Crafting.chests_about(d, d.footprint_at(at))
	check(about.size() == 2 and about[0] == mine and about[1] == before, "the open one, the one beside it, not the one behind the wall")
	var inv: Inventory = Inventory.new()
	inv.slots[inv.hotbar_size] = ItemStack.new(&"planks", 8, 0)
	var m: Storage.Stowed = Storage.stow(inv, about)
	check(mine.slots[0].count == most and before.slots[0].count == most and shut.slots[0].count == most - 3 and inv.count_of(&"planks") == 2 and m.full,
		"the open one filled, then its neighbour; the rest stays in the bag")
	# Past a wall's end the line from one chest crosses it and the line back does not: neither reaches the other.
	d = WorldData.new(Vector2i(40, 24))
	d.map_id = Config.MAP_DUNGEON
	var up: Vector2i = Vector2i(15, 6)
	var down: Vector2i = Vector2i(13, 8)
	var a: WorldData.Chest = chest(d, up)
	var b: WorldData.Chest = chest(d, down)
	check(Crafting.chests_about(d, d.footprint_at(up)) == [a, b] and Crafting.chests_about(d, d.footprint_at(down)) == [b, a], "no wall: each reaches the other")
	d.set_value(WorldData.Layer.WALL, Vector2i(14, 6), Walls.pack(Walls.KIND_STONE, 0))
	check(Crafting._walled_off(d, d.footprint_at(up), d.footprint_at(down)) != Crafting._walled_off(d, d.footprint_at(down), d.footprint_at(up)), "setup: walled off one way alone")
	check(Crafting.chests_about(d, d.footprint_at(up)) == [a] and Crafting.chests_about(d, d.footprint_at(down)) == [b], "a wall in one of the two ways: neither")


func _check_near() -> void:
	var far: int = Config.CRAFT_CHEST_TILES
	var d: WorldData = world_with_anvil()
	check(Crafting.chests_near(d, anvil(d)).is_empty(), "no chest: none")
	var south: WorldData.Chest = chest(d, ANVIL_AT + Vector2i(0, far))
	var east: WorldData.Chest = chest(d, ANVIL_AT + Vector2i(Config.ANVIL_FOOTPRINT.x + 1, 0))
	var north: WorldData.Chest = chest(d, ANVIL_AT + Vector2i(0, -far))
	chest(d, ANVIL_AT + Vector2i(-far - Config.CHEST_FOOTPRINT.x, 0))
	chest(d, ANVIL_AT + Vector2i(0, far + 2))
	check_eq(Crafting.chests_near(d, anvil(d)), [east, north, south] as Array[WorldData.Chest],
		"the nearest first, then row by row, an empty one too; not one %d tiles off" % (far + 1))
	d.put_placeable(Rect2i(ANVIL_AT + Vector2i(-far - Config.CHEST_FOOTPRINT.x, 0), Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_NONE)
	var west: WorldData.Chest = chest(d, ANVIL_AT + Vector2i(-far - Config.CHEST_FOOTPRINT.x + 1, 0))
	check(Crafting.chests_near(d, anvil(d)).has(west), "%d tiles off: its near end counts" % far)
	# A wall between hides the one behind it alone; a door too, open or shut; so does a house of the village.
	for kind: int in [Walls.KIND_STONE, Walls.KIND_ROCK, Walls.KIND_DOOR, Walls.KIND_DOOR_OPEN]:
		for x: int in range(ANVIL_AT.x - 4, ANVIL_AT.x + 8):
			d.set_value(WorldData.Layer.WALL, Vector2i(x, ANVIL_AT.y + 2), Walls.pack(kind, 0))
		var near: Array[WorldData.Chest] = Crafting.chests_near(d, anvil(d))
		check(not near.has(south) and near.has(north) and near.has(east), "behind %s" % Walls.KIND_NAMES[kind])
	for x: int in range(ANVIL_AT.x - 4, ANVIL_AT.x + 8):
		d.set_value(WorldData.Layer.WALL, Vector2i(x, ANVIL_AT.y + 2), 0)
	check(Crafting.chests_near(d, anvil(d)).has(south), "the wall gone: it counts again")
	# Between the anvil and the chest beside it, one tile of wall: on their own row, or a row up with its face on theirs. A door open or shut the same.
	var gap: Vector2i = ANVIL_AT + Vector2i(Config.ANVIL_FOOTPRINT.x, 0)
	for up: int in [0, 1]:
		for kind: int in [Walls.KIND_STONE, Walls.KIND_DOOR, Walls.KIND_DOOR_OPEN]:
			d.set_value(WorldData.Layer.WALL, gap + Vector2i(0, -up), Walls.pack(kind, 0))
			var row: Array[WorldData.Chest] = Crafting.chests_near(d, anvil(d))
			check(not row.has(east) and row.has(north) and row.has(south), "past %s, %s" % [Walls.KIND_NAMES[kind], "over its face" if up == 1 else "on its own row"])
		d.set_value(WorldData.Layer.WALL, gap + Vector2i(0, -up), 0)
	var house: Rect2i = Rect2i(ANVIL_AT + Vector2i(0, 2), Vector2i(3, 1))
	d.put_placeable(house, WorldData.PLACEABLE_VILLAGE)
	check(not Crafting.chests_near(d, anvil(d)).has(south) and Crafting.chests_near(d, anvil(d)).has(north), "behind a house")
	d.put_placeable(house, WorldData.PLACEABLE_NONE)
	check(Crafting.chests_near(d, Crafting.hand_station(d.map_id)).is_empty(), "by hand: the bag alone")
	var gone: Crafting.StationAt = anvil(d)
	gone.map = Config.MAP_SURFACE
	check(Crafting.chests_near(d, gone).is_empty() and Crafting.chests_near(null, gone).is_empty() and Crafting.chests_near(d, null).is_empty(), "another map's: none")
	gone = anvil(d)
	d.put_placeable(gone.rect, WorldData.PLACEABLE_NONE)
	check(Crafting.chests_near(d, gone).is_empty(), "the station gone: none")


func _check_plan() -> void:
	var i: Crafting.Ingredient = Crafting.recipe(&"armor_t2").inputs[0]
	var inv: Inventory = Inventory.new()
	var near: WorldData.Chest = box([ItemStack.new(i.item, 1, maxi(i.grade, 0)), null, ItemStack.new(i.item, 1, maxi(i.grade, 0))])
	var next: WorldData.Chest = box([ItemStack.new(i.item, i.count, maxi(i.grade, 0))])
	inv.add(i.item, 1)
	var from: Array[String] = []
	for t: Crafting.Take in Crafting.plan(inv, i, [near, next]):
		from.append("%s%d:%d" % ["bag" if t.chest == null else "near" if t.chest == near else "next", t.slot, t.count])
	check_eq(from, ["bag0:1", "near2:1", "near0:1", "next0:%d" % (i.count - 3)] as Array[String], "the bag, then the nearest chest, its last slot first")
	check_eq(Crafting.have_input(inv, i, [near, next]), 3 + i.count, "all of it counted")
	check_eq(Crafting.from_chests(inv, i, [near, next]), i.count - 1, "what comes out of the chests")
	inv.add(i.item, i.count)
	check_eq(Crafting.from_chests(inv, i, [near, next]), 0, "enough in the bag: nothing out of them")
	check(Crafting.plan(inv, i, [near, next]).all(func(t: Crafting.Take) -> bool: return t.count > 0), "nor a take of none")
	# Any of an input's items out of a chest, not its first alone.
	var kinds: int = 0
	for r: Crafting.Recipe in Crafting.recipes():
		for g: Crafting.Ingredient in r.inputs:
			for id: StringName in g.others:
				if g.stays or r.tomb:  # the tomb's crystals: test_vow
					continue
				kinds += 1
				var other: WorldData.Chest = box([ItemStack.new(id, g.count, maxi(g.grade, 0))])
				check(Crafting.chests_have(g, [other]) == g.count and Crafting.from_chests(Inventory.new(), g, [other]) == g.count, "%s: %s out of a chest" % [r.id, id])
	check(kinds > 0, "setup: some input takes several items")
	# Gear in a chest is never a material, whatever a recipe asks for.
	var blade: Crafting.Ingredient = Crafting.Ingredient.new(&"sword_t1", 1)
	var rack: WorldData.Chest = box([ItemStack.new(&"sword_t1", 1, 0, 9), ItemStack.new(&"sword_t1", 1, 0)])
	check(Crafting.chests_have(blade, [rack]) == 0 and Crafting.plan(Inventory.new(), blade, [rack]).is_empty(), "gear stays in its chest")
	# The exact grade first, the bag's then a chest's; only then a finer one, the bag's first.
	for r: Crafting.Recipe in Crafting.recipes():
		for g: Crafting.Ingredient in r.inputs:
			if not g.or_finer or g.grade < 0:
				continue
			var herbs: Inventory = Inventory.new()
			herbs.add(g.item, 1, ItemDB.Grade.FINE)
			herbs.add(g.item, 1, g.grade)
			var store: WorldData.Chest = box([ItemStack.new(g.item, 1, g.grade), ItemStack.new(g.item, 9, ItemDB.Grade.FINE)])
			var four: Crafting.Ingredient = Crafting.Ingredient.new(g.item, 4, g.grade)
			four.or_finer = true
			var order: Array[String] = []
			for t: Crafting.Take in Crafting.plan(herbs, four, [store]):
				order.append("%s %d:%d" % ["bag" if t.chest == null else "chest", t.grade, t.count])
			check_eq(order, ["bag %d:1" % g.grade, "chest %d:1" % g.grade, "bag %d:1" % ItemDB.Grade.FINE, "chest %d:1" % ItemDB.Grade.FINE] as Array[String],
				"%s: the exact ones, then the finer" % r.id)
			# A full bag whose one slot to free holds the finer herb, which the plan leaves there: no room, and nothing moves.
			var others: WorldData.Chest = box([])
			for o: Crafting.Ingredient in r.inputs:
				Storage.put_in(others.slots, ItemStack.new(o.item, o.count, maxi(o.grade, 0)), o.count)
			var full: Inventory = knowing(r)
			for s: int in full.size():
				full.slots[s] = ItemStack.new(&"sword", 1, 0)
			full.slots[5] = ItemStack.new(g.item, 1, ItemDB.Grade.FINE)
			check(Crafting.exact_inputs(full, r, [others]), "%s: at its own grade out of the chest" % r.id)
			var was: String = others.describe()
			check_eq(Crafting.craft(r, "herbalist", full, null, null, [others]).why, Crafting.WHY_NO_ROOM, "%s: the finer herb frees no slot" % r.id)
			check(others.describe() == was and full.slots[5].count == 1, "%s: nothing moved" % r.id)


## Every recipe an item comes out of: from a chest alone, from both, and refused with nothing touched.
func _check_craft() -> void:
	for r: Crafting.Recipe in Crafting.recipes():
		if r.is_upgrade() or r.is_repair() or r.enchants() or r.sets_fight() or r.forges:  # what is forged anew needs no room: test_third_gear
			continue
		var who: String = "paladin" if r.classes.is_empty() else r.classes[0]
		var inv: Inventory = knowing(r)
		var store: WorldData.Chest = box([])
		for i: Crafting.Ingredient in r.inputs:
			Storage.put_in(store.slots, ItemStack.new(i.item, i.count + 1, maxi(i.grade, 0)), i.count + 1)
		check_eq(Crafting.refusal(r, who, inv), Crafting.WHY_MISSING, "%s: without the chest as before" % r.id)
		check_eq(Crafting.craft(r, who, inv).why, Crafting.WHY_MISSING, "%s: nor made" % r.id)
		# No room for what is made: the materials in the chest free none.
		var full: Inventory = knowing(r)
		for s: int in full.size():
			full.slots[s] = ItemStack.new(&"sword", 1, 0)
		var before: String = store.describe()
		check_eq(Crafting.craft(r, who, full, null, null, [store]).why, Crafting.WHY_NO_ROOM, "%s: a full bag" % r.id)
		check_eq(store.describe(), before, "%s: and the chest untouched" % r.id)
		var first: Crafting.Ingredient = r.inputs[0]
		inv.add(first.item, 1, maxi(first.grade, 0))
		var o: Crafting.Outcome = Crafting.craft(r, who, inv, null, null, [store])
		var need: int = -1
		for i: Crafting.Ingredient in r.inputs:
			need += i.count
		if not check(o.ok() and o.stored == need, "%s: one from the bag, %d from the chest (%s %d)" % [r.id, need, o.why, o.stored]):
			continue
		check_eq(inv.count_of(r.output, r.out_grade), r.out_count, "%s: made, into the bag" % r.id)
		check_eq(in_chest(store, first.item), 2, "%s: only what it takes left the chest" % r.id)


## What a chest never gives: a piece of gear, the relic of an altar's raise, and the money of a boss's call. A repair's material it does.
func _check_bag_only() -> void:
	for r: Crafting.Recipe in Crafting.recipes():
		var inv: Inventory = knowing(r)
		var store: WorldData.Chest = box([])
		for i: Crafting.Ingredient in r.inputs:
			Storage.put_in(store.slots, ItemStack.new(i.item, i.count, maxi(i.grade, 0)), i.count)
		var before: String = store.describe()
		if r.sets_fight():
			check(Crafting.stores(r, [store]).is_empty() and not str(InfoCard.of_recipe(r, "paladin", inv, null, null, null, [store]).blocks).contains("창고에서"),
				"%s: its money is the bag's (the call: test_boss2)" % r.id)
		elif r.is_upgrade():
			check(not Crafting.craft(r, "paladin", inv, WorldProgress.new(), null, [store]).ok() and store.describe() == before, "%s: its relic is brought" % r.id)
		elif r.enchants():
			check(not Crafting.craft(r, "paladin", inv, null, null, [store]).ok() and store.describe() == before, "%s: not on a piece in a chest" % r.id)
		elif r.is_repair():
			store.slots[store.slots.size() - 1] = ItemStack.new(r.repair, 1, 0, 3)
			before = store.describe()
			check(not Crafting.craft(r, "paladin", inv, null, null, [store]).ok() and store.describe() == before, "%s: nor one in a chest mended" % r.id)
			inv.slots[0] = ItemStack.new(r.repair, 1, 0, 5)
			var o: Crafting.Outcome = Crafting.craft(r, "paladin", inv, null, null, [store])
			check(o.ok() and o.stored == r.inputs[0].count and inv.slots[0].durability == inv.slots[0].max_durability(), "%s: with the chest's material (%s)" % [r.id, o.why])
			check_eq(store.slots[store.slots.size() - 1].durability, 3, "%s: the one in the chest as it was" % r.id)


## Each recipe's card with all of it in a chest: its rows fit, over the player's head as without.
func _check_cards() -> void:
	var inside: int = InfoCard.WIDTH - 2 * InfoCard.PAD
	for r: Crafting.Recipe in Crafting.recipes():
		for left: int in [0, 1]:
			var inv: Inventory = knowing(r)
			if r.is_repair():
				inv.slots[0] = ItemStack.new(r.repair, 1, 0, 5)
			elif r.enchants():
				inv.slots[0] = ItemStack.new(r.inputs[0].items()[0], 1, 0, 50)
			var store: WorldData.Chest = box([])
			for i: Crafting.Ingredient in r.inputs:
				if not i.stays:
					Storage.put_in(store.slots, ItemStack.new(i.item, 100, maxi(i.grade, 0)), i.count - left if left > 0 else 100)
			for at: int in 8:
				var who: String = ["paladin", "miner", "herbalist", "archer"][at / 2]
				var many: bool = at % 2 == 1  # as the panel shows it offline: with the line of a Shift+click
				var c: InfoCard.Content = InfoCard.of_recipe(r, who, inv, null, null, null, [store], many)
				var told: bool = c.says(NamesKo.hint("craft_many")) and c.says(NamesKo.hint("craft")) or c.says(NamesKo.hint("craft_or_many"))
				check_eq(told, many and Crafting.makes_many(r) and Crafting.refusal(r, who, inv, null, null, [store]).is_empty(), "%s for a %s: Shift told of" % [r.id, who])
				for i: Crafting.Ingredient in r.inputs:
					var n: int = Crafting.from_chests(inv, i, Crafting.stores(r, [store]))
					if n > 0:
						check(_tells_stored(c, i, n), "%s for a %s: %d of %s out of the chest, beside it or right under it" % [r.id, who, n, i.item])
				var rows: Array[Array] = InfoCard.rows_of(c)
				var h: int = InfoCard.height_of(c, rows.size())
				check(h <= InfoCard.BESIDE_MAX_H, "%s for a %s: %d px" % [r.id, who, h])
				for row: Array in rows:
					for seg: Array in row:
						var x: int = seg[0]
						var text: String = seg[1]
						check(x + UiText.width(text) + InfoCard.RIM <= inside, "%s: '%s' fits" % [r.id, text])
					var last: String = row[row.size() - 1][1]
					check(not last.strip_edges().ends_with("·") and not last.is_valid_int(), "%s for a %s: nothing hangs, '%s'" % [r.id, who, last])


	# Two items for one input, one in the bag and the other in a chest: the whole line, with nothing left hanging at a row's end.
	for r: Crafting.Recipe in Crafting.recipes():
		for i: Crafting.Ingredient in r.inputs:
			if i.others.is_empty() or i.stays or i.count < 2:
				continue
			var inv: Inventory = knowing(r)
			if r.is_repair():
				inv.slots[0] = ItemStack.new(r.repair, 1, 0, 5)
			inv.add(i.others[0], 1, maxi(i.grade, 0))
			var store: WorldData.Chest = box([ItemStack.new(i.item, 100, maxi(i.grade, 0))])
			var c: InfoCard.Content = InfoCard.of_recipe(r, "paladin", inv, null, null, null, [store])
			var rows: Array[Array] = InfoCard.rows_of(c)
			check(InfoCard.height_of(c, rows.size()) <= InfoCard.BESIDE_MAX_H, "%s, both kinds: %d px" % [r.id, InfoCard.height_of(c, rows.size())])
			for row: Array in rows:
				var last: String = row[row.size() - 1][1]
				check(not last.ends_with("·"), "%s, both kinds: '%s'" % [r.id, last])


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save"]))
	add_node(main)
	await await_frames(2)
	main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-gear=chest", "--frames=1"])))
	await await_frames(GearShow.AFTER + 3)
	var inv: Inventory = main.player.inventory
	var panel: CraftingPanel = main.hud.crafting
	var r: Crafting.Recipe = panel.selected_recipe()
	if not check(main.crafting_open() and r != null and r.id == &"armor_t2" and _boxes(panel.chests).size() == 1, "the show: the anvil's panel, a chest beside it"):
		return
	for k: int in inv.size():
		if inv.slots[k] != null and inv.slots[k].id == &"ore_silver":
			inv.slots[k] = null  # its ore would do as well (test_chain)
	var store: WorldData.Chest = panel.chests[0]
	var i: Crafting.Ingredient = r.inputs[0]
	var held: int = inv.count_of(i.item)
	var stored: int = in_chest(store, i.item)
	check(held > 0 and held < i.count and held + stored >= i.count, "some in the bag, the rest in the chest: %d + %d" % [held, stored])
	check(panel.card(main.player).says("%s %d/%d · 창고에서 %d" % [NamesKo.ingredient(i), held + stored, i.count, i.count - held]), "the card says where it comes from")
	# Kept: the chest beside the anvil counts, wherever he goes.
	main.hud.pin_row(panel.selected)
	main.close_crafting()
	await _looks()
	check_eq(main.hud.pin_line()[1], NamesKo.pin_where(r), "kept: nothing short")
	# Which chests there are is looked up anew every Main.PIN_LOOK_TICKS: one taken away, one put back.
	var d: WorldData = main.current_world().data
	var stands: Vector2i = d.chests.find_key(store)
	var stood: Rect2i = d.footprint_at(stands)
	for there: bool in [false, true]:
		d.put_placeable(stood, WorldData.PLACEABLE_CHEST if there else WorldData.PLACEABLE_NONE)
		for n: int in Main.PIN_LOOK_TICKS + 2:
			await (Engine.get_main_loop() as SceneTree).physics_frame
		await await_frames(1)
		check(main.hud.pin_chests.has(store) == there and (main.hud.pin_line()[1] == NamesKo.pin_where(r)) == there, "the chest there: %s" % there)
	store.slots.fill(null)
	await _looks()
	check_eq(main.hud.pin_line()[1], NamesKo.pin_short(r, inv), "the chest emptied: short again")
	for g: Crafting.Ingredient in r.inputs:
		Storage.put_in(store.slots, ItemStack.new(g.item, g.count, maxi(g.grade, 0)), g.count)
	main.player.teleport(main.player.sim_position + Vector2(0, 6 * Config.TILE))
	await _looks()
	check_eq(main.hud.pin_line()[1], NamesKo.pin_where(r), "filled, and he walked away: still counted")
	main.player.teleport(main.player.sim_position - Vector2(0, 6 * Config.TILE))
	# Made: out of the chest, the panel open, and kept no more.
	var at: Crafting.StationAt = Crafting.station_of_kind_near(main.current_world().data, main.player.sim_position, Crafting.ANVIL)
	main.open_crafting(at)
	var had: int = main._pieces(r.output)  # what he made goes on (Main._watch_up)
	stored = in_chest(store, i.item)
	main.craft_row(panel.recipes.find(r))
	await _looks()
	check_eq(main._pieces(r.output), had + 1, "made")
	check(inv.count_of(i.item) == 0 and in_chest(store, i.item) == stored - (i.count - held), "the bag's first, then the chest's")
	check(main.hud.pinned == null, "and no longer kept")
	# A sword mended with the chest's iron alone, by the panel's row: it leaves the chest, and the metal is hot.
	var mend: Crafting.Recipe = Crafting.recipe(&"repair_sword_t1")
	var iron: Crafting.Ingredient = mend.inputs[0]
	var blade: ItemStack = null
	for s: int in inv.size():
		var held_there: ItemStack = inv.stack_at(s)
		if held_there != null and held_there.id == iron.item:
			inv.slots[s] = null
		elif held_there != null and held_there.id == &"sword_t1":
			blade = held_there
	inv.seen[iron.item] = true
	inv.seen[&"sword_t1"] = true
	if check(blade != null, "an iron sword in the bag"):
		blade.durability = 5
		store.slots.fill(null)
		Storage.put_in(store.slots, ItemStack.new(iron.item, 3, maxi(iron.grade, 0)), 3)
		panel.refresh()
		check(panel.mends_from_chest(mend, iron.item) and not panel.mends_from_chest(mend, &"planks"), "its iron marked as the chest's")
		inv.add(iron.item, iron.count, maxi(iron.grade, 0))
		check(not panel.mends_from_chest(mend, iron.item), "enough in the bag: no mark")
		for s: int in inv.size():
			if inv.stack_at(s) != null and inv.stack_at(s).id == iron.item:
				inv.slots[s] = null
		await _looks()
		var rang: int = Sfx._live.played.get(&"craft_anvil", 0)
		OS.delay_msec(SfxTable.gap_ms(&"craft_anvil") + 5)
		main.craft_row(panel.recipes.find(mend))
		await _looks()
		check_eq(Sfx._live.played.get(&"craft_anvil", 0), rang + 1, "heard once, though nothing left the bag")
		check(blade.durability == blade.max_durability() and in_chest(store, iron.item) == 3 - iron.count and panel.hammer != null, "mended with the chest's iron")
	# The armour he wears mended the same way: heard too. Gear wearing down with the panel open is not.
	var patch: Crafting.Recipe = Crafting.recipe(&"repair_armor_t1")
	var plate: Crafting.Ingredient = patch.inputs[0]
	var bare: ItemStack = inv.armor
	inv.armor = ItemStack.new(&"armor_t1", 1, 0, 5)
	inv.seen[plate.item] = true
	inv.seen[&"armor_t1"] = true
	for s: int in inv.size():
		if inv.stack_at(s) != null and (inv.stack_at(s).id == plate.item or inv.stack_at(s).id == &"armor_t1"):
			inv.slots[s] = null
	store.slots.fill(null)
	Storage.put_in(store.slots, ItemStack.new(plate.item, plate.count, maxi(plate.grade, 0)), plate.count)
	panel.hammer = null
	panel.refresh()
	await _looks()
	var clangs: int = Sfx._live.played.get(&"craft_anvil", 0)
	OS.delay_msec(SfxTable.gap_ms(&"craft_anvil") + 5)
	inv.armor.durability -= 1
	await _looks()
	check_eq(Sfx._live.played.get(&"craft_anvil", 0), clangs, "worn down a little: no hammer")
	main.craft_row(panel.recipes.find(patch))
	await _looks()
	check(inv.armor.durability == inv.armor.max_durability() and in_chest(store, plate.item) == 0, "the armour he wears, mended with the chest's")
	check_eq(Sfx._live.played.get(&"craft_anvil", 0), clangs + 1, "and heard")
	inv.armor = bare
	panel.hammer = null
	# In a session (either side) the same chests; the host's answer alone moves anything (SessionHost._craft).
	check(main._craft_chests(at).has(store), "alone: the chest")
	store.slots.fill(null)
	for g: Crafting.Ingredient in r.inputs:
		for s: int in inv.size():
			if inv.stack_at(s) != null and inv.stack_at(s).id == g.item:
				inv.slots[s] = null
	var full: Array[ItemStack] = []
	for g: Crafting.Ingredient in r.inputs:
		full.append(ItemStack.new(g.item, g.count, maxi(g.grade, 0)))
	var where: Vector2i = d.chests.find_key(store)
	# Another chest a tile past the reach has it all: neither the panel nor what is said at once counts it.
	var out_of_reach: Rect2i = Rect2i()
	for y: int in range(-8, 9):
		for x: int in range(-10, 11):
			var spot: Rect2i = Rect2i(at.rect.position + Vector2i(x, y), Config.CHEST_FOOTPRINT)
			if d.in_bounds(spot.position) and d.in_bounds(spot.end - Vector2i.ONE) and Crafting._gap(spot, at.rect) == Config.CRAFT_CHEST_TILES + 1 \
					and range(3).all(func(k: int) -> bool: return d.get_value(WorldData.Layer.PLACEABLE, spot.position + Vector2i(k, 0)) == WorldData.PLACEABLE_NONE):
				out_of_reach = spot
	if check(out_of_reach.has_area(), "setup: room for a chest out of reach"):
		d.put_placeable(out_of_reach, WorldData.PLACEABLE_CHEST)
		for k: int in full.size():
			d.chest_at(out_of_reach.position).slots[k] = full[k].copy()
	for role: NetSession.Role in [NetSession.Role.HOST, NetSession.Role.CLIENT] as Array[NetSession.Role]:
		main.net.role = role
		check(main._craft_chests(at).has(store), "in a session: the chest too")
		var ask: NetProtocol.InputFrame = Main.craft_request(Crafting.index_of(r.id))
		main._recount_chests()
		panel.selected = panel.recipes.find(r)
		panel.hammer = null  # the last one made has cooled
		check_eq(RequestHint.refused(main.player, ask, RequestHint.Around.new())[0], Crafting.WHY_MISSING, "the chest empty: told at once it is missing")
		check(not panel.card(main.player).says(NamesKo.hint("craft")), "and the card does not say to press")
		for k: int in full.size():
			main.current_world().apply_edit(EditLog.WorldEdit.chest_slot(where, k, full[k]))  # as the host's edits come
		panel._batch = Crafting.Batch.new()  # refresh() forgets it and draws again
		main._redraw_chest()
		check(panel._batch == null, "the open panel is gone over again")
		panel._batch = Crafting.Batch.new()
		main._redraw_chest()
		check(panel._batch != null, "and with nothing new it is not")
		check_eq(RequestHint.refused(main.player, ask, RequestHint.Around.new())[0], "", "filled by another: nothing against it")
		check(panel.card(main.player).says(NamesKo.hint("craft")), "and the card says to press")
		main.hud._pin(r)
		main.hud.pin_chests = []
		for n: int in Main.PIN_LOOK_TICKS + 1:
			main._ticks_run += 1
			main._check_crafting()
		check(_boxes(main.hud.pin_chests) == [store] and main.hud._pin_full(), "kept: the chest counts here too, role %d" % role)
		main.hud._pin(null)
		var bag_was: String = inv.describe()
		var chest_was: String = store.describe()
		main.craft_row(panel.recipes.find(r))
		check(inv.describe() == bag_was and store.describe() == chest_was and main.net.local_ops.size() == 1, "asked for, nothing moved here")
		main.net.local_ops.clear()
		for k: int in full.size():
			main.current_world().apply_edit(EditLog.WorldEdit.chest_slot(where, k, null))
		main._redraw_chest()
		d.put_placeable(stood, WorldData.PLACEABLE_NONE)
		for n: int in Main.PIN_LOOK_TICKS + 1:
			main._ticks_run += 1
			main._check_crafting()
		check(main.crafting_open() and _boxes(panel.chests).is_empty(), "taken away by another: out of the panel")
		d.put_placeable(stood, WorldData.PLACEABLE_CHEST)
	# Two anvils in reach, the farther one aimed at: alone that one; in a session the nearer, which is the one the host takes (the request names none).
	var feet: Vector2i = Aim.feet_cell(main.player.sim_position)
	var other: Rect2i = Rect2i()
	for y: int in range(-3, 4):
		for x: int in range(-3, 4):
			var there: Rect2i = Rect2i(feet + Vector2i(x, y), Config.ANVIL_FOOTPRINT)
			var free: bool = true
			for c: Vector2i in [there.position, there.end - Vector2i.ONE] as Array[Vector2i]:
				free = free and d.in_bounds(c) and d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE
			if free and not there.has_point(feet) and Crafting.tiles_to(feet, there) == Config.STATION_REACH_TILES:
				other = there
	if check(other.has_area() and Crafting.tiles_to(feet, at.rect) < Config.STATION_REACH_TILES, "setup: room for a second anvil, farther"):
		d.put_placeable(other, WorldData.PLACEABLE_ANVIL)
		main.hud._pin(r)
		for role: NetSession.Role in [NetSession.Role.OFFLINE, NetSession.Role.CLIENT, NetSession.Role.OFFLINE, NetSession.Role.HOST] as Array[NetSession.Role]:
			main.net.role = role
			main.close_crafting()
			main.open_crafting(Crafting.station_aimed(d, main.player.sim_position, other.position))
			check_eq(panel.station.rect, other if role == NetSession.Role.OFFLINE else at.rect, "the farther anvil aimed at, role %d" % role)
			check_eq(main.hud.pin_station.rect, panel.station.rect, "the kept recipe's chests are looked for at the same one, role %d" % role)
		main.hud._pin(null)
		d.put_placeable(other, WorldData.PLACEABLE_NONE)
	main.net.role = NetSession.Role.OFFLINE
	main.close_crafting()
	check(panel.chests.is_empty(), "closed: no chest held on to")
	main.queue_free()
	await await_frames(1)


## What a Shift+click makes several of, and its card says so where there is room.
func _check_many() -> void:
	for one: StringName in [&"sword_t1", &"armor_t2", &"repair_sword_t1", &"workbench", &"anvil", &"storage_chest", &"axe", &"hoe", &"watering_can",
			Config.ALTAR_UPGRADE, Config.CALL_LEADER, Config.CALL_SAINT] as Array[StringName]:
		check(Crafting.recipe(one) != null and not Crafting.makes_many(Crafting.recipe(one)), "%s: one at a time" % one)
	for several: StringName in [&"ingot_iron", &"ingot_silver", &"planks", &"torch"] as Array[StringName]:
		check(Crafting.makes_many(Crafting.recipe(several)), "%s: several" % several)
	var untold: PackedStringArray = []
	for r: Crafting.Recipe in Crafting.recipes():
		var inv: Inventory = knowing(r)
		for i: Crafting.Ingredient in r.inputs:
			inv.add(i.item, i.count, maxi(i.grade, 0))
		var who: String = "herbalist" if r.classes.is_empty() else r.classes[0]
		var c: InfoCard.Content = InfoCard.of_recipe(r, who, inv, null, null, null, [], true)
		check(InfoCard.height_of(c, InfoCard.rows_of(c).size()) <= InfoCard.BESIDE_MAX_H, "%s: %d px" % [r.id, InfoCard.height_of(c, InfoCard.rows_of(c).size())])
		if (c.says(NamesKo.hint("craft_many")) and c.says(NamesKo.hint("craft")) or c.says(NamesKo.hint("craft_or_many"))) != Crafting.makes_many(r):
			untold.append(r.id)
		check(not InfoCard.of_recipe(r, who, inv, null).says(NamesKo.hint("craft_many")), "%s: nothing of it where it is not asked for" % r.id)
		var bare: InfoCard.Content = InfoCard.of_recipe(r, who, knowing(r), null, null, null, [], true)
		check(not bare.says(NamesKo.hint("craft_many")) and not bare.says(NamesKo.hint("craft_or_many")), "%s: nor when it cannot be made" % r.id)
	check(untold.is_empty(), "the cards with no room for it: %s" % ", ".join(untold))
	for words: String in ["craft_many", "craft_or_many"]:
		check(NamesKo.hint(words).contains("%d회" % Config.CRAFT_MANY), "%s: the number is the rule's" % words)
	check(UiText.width(NamesKo.hint("craft_or_many")) <= InfoCard.row_width(), "in one row")


## What a Shift+click would make (Crafting.batch), tried on copies; and the card's sums are what those crafts then take, from the bag and the chest.
func _check_batch() -> void:
	# The widest: hundreds of everything, most of it in the chest.
	for r: Crafting.Recipe in Crafting.recipes():
		var rich: Inventory = knowing(r)
		var full: WorldData.Chest = box([])
		for i: Crafting.Ingredient in r.inputs:
			if not i.stays:
				rich.add(i.item, 1, maxi(i.grade, 0))
				Storage.put_in(full.slots, ItemStack.new(i.item, 999, maxi(i.grade, 0)), 200)
		var by: String = "herbalist" if r.classes.is_empty() else r.classes[0]
		for sums: bool in [false, true]:
			var wide: InfoCard.Content = InfoCard.of_recipe(r, by, rich, null, null, null, [full], true, Crafting.batch(r, by, rich, null, null, [full]), sums)
			check(InfoCard.height_of(wide, InfoCard.rows_of(wide).size()) <= InfoCard.BESIDE_MAX_H, "%s of hundreds: %d px" % [r.id, InfoCard.height_of(wide, InfoCard.rows_of(wide).size())])
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var seen: Dictionary[int, bool] = {}
	var spared: int = 0
	for r: Crafting.Recipe in Crafting.recipes():
		var who: String = "herbalist" if r.classes.is_empty() else r.classes[0]
		if not Crafting.makes_many(r):
			check_eq(Crafting.batch(r, who, knowing(r)).times, 0, "%s: no batch" % r.id)
			continue
		for turn: int in 12:
			var inv: Inventory = knowing(r)
			var store: WorldData.Chest = box([])
			for i: Crafting.Ingredient in r.inputs:
				for id: StringName in i.items():
					var own: int = maxi(i.grade, 0)
					inv.add(id, rng.randi_range(0, 3 * i.count), own)
					Storage.put_in(store.slots, ItemStack.new(id, 999, own), rng.randi_range(0, 3 * i.count))
					if i.or_finer:
						inv.add(id, rng.randi_range(0, 3 * i.count), ItemDB.Grade.FINE)
						Storage.put_in(store.slots, ItemStack.new(id, 999, ItemDB.Grade.FINE), rng.randi_range(0, 3 * i.count))
			var was: String = inv.describe() + store.describe()
			var b: Crafting.Batch = Crafting.batch(r, who, inv, null, null, [store])
			check_eq(inv.describe() + store.describe(), was, "%s: only tried" % r.id)
			seen[b.times] = true
			spared += 1 if b.spares else 0
			check(not b.spares or b.times < Config.CRAFT_MANY, "%s: all five made, nothing left off before" % r.id)
			var c: InfoCard.Content = InfoCard.of_recipe(r, who, inv, null, null, null, [store], true, b, true)
			check(InfoCard.height_of(c, InfoCard.rows_of(c).size()) <= InfoCard.BESIDE_MAX_H, "%s x%d: %d px" % [r.id, b.times, InfoCard.height_of(c, InfoCard.rows_of(c).size())])
			if b.times == 0:
				check(not Crafting.refusal(r, who, inv, null, null, [store]).is_empty(), "%s: none, for it cannot be made" % r.id)
				continue
			check(c.says(NamesKo.batch(b)) and (b.spares or c.says(NamesKo.hint("craft"))) or not b.spares and c.says(NamesKo.batch(b, true)), "%s: %d times, said, and that the finer stay" % [r.id, b.times])
			var by_pad: InfoCard.Content = InfoCard.of_recipe(r, who, inv, null, null, null, [store], true, b)
			check(by_pad.says(NamesKo.batch(b)) and by_pad.says(NamesKo.hint("craft")) or by_pad.says(NamesKo.batch(b, true)), "%s: a controller's card says what one press does too" % r.id)
			var out: int = 0
			for i: Crafting.Ingredient in r.inputs:
				var all: Crafting.Ingredient = Crafting.input_of(i, b.times)
				var n: int = Crafting.from_chests(inv, all, [store])
				out += n
				check(Crafting.have_input(inv, all, [store]) >= all.count and (n == 0 or _tells_stored(c, all, n)), "%s x%d: %d of %s out of the chest" % [r.id, b.times, n, i.item])
			var stored: int = 0
			for n: int in b.times:
				var o: Crafting.Outcome = Crafting.craft(r, who, inv, null, null, [store])
				check(o.ok(), "%s: time %d of %d: %s" % [r.id, n + 1, b.times, o.why])
				stored += o.stored
			check_eq(stored, out, "%s x%d: as many out of the chest as the card said" % [r.id, b.times])
	check(range(Config.CRAFT_MANY + 1).all(func(n: int) -> bool: return seen.has(n)) and spared > 0, "setup: every count came up, and some spared the finer: %s, %d" % [seen.keys(), spared])
	var most: Crafting.Batch = Crafting.Batch.new()
	most.times = Config.CRAFT_MANY
	for spares: bool in [false, true]:
		most.spares = spares
		for tight: bool in [false, true]:
			check(UiText.width(NamesKo.batch(most, tight)) <= InfoCard.row_width() and NamesKo.batch(most, tight).contains("%d회" % most.times), "'%s' in one row" % NamesKo.batch(most, tight))


static func _hold_shift(down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = KEY_SHIFT
	e.physical_keycode = KEY_SHIFT
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _check_main_many() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save"]))
	add_node(main)
	await await_frames(2)
	main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-gear=many", "--frames=1"])))
	await await_frames(GearShow.AFTER + 3)
	var inv: Inventory = main.player.inventory
	var panel: CraftingPanel = main.hud.crafting
	var r: Crafting.Recipe = panel.selected_recipe()
	if not check(main.crafting_open() and r != null and r.id == &"ingot_silver", "the show: the silver ingot's row"):
		return
	var ore: Crafting.Ingredient = r.inputs[0]
	check_eq(inv.count_of(r.output) - 2, Config.CRAFT_MANY * r.out_count, "%d made at once, beside the kit's two" % Config.CRAFT_MANY)
	inv.clear()
	inv.add(ore.item, 2 * ore.count)
	# Fewer than that: what there is. A plain click one. Both by the panel's own click.
	var at: Vector2 = Rect2(panel.row_rect(panel.selected)).get_center()
	var had: int = inv.count_of(r.output)
	main.hud.pad_at = at
	main.hud.pad_click(true)  # the controller's X, the mouse's Shift+click
	main.hud.pad_at = Hud.NOWHERE
	check(inv.count_of(ore.item) == 0 and inv.count_of(r.output) == had + 2 * r.out_count, "the two left")
	check(main.hud.refused_now().is_empty(), "and not a word of what is short: %s" % main.hud.refused_now())
	inv.add(ore.item, 3 * ore.count)
	main.net.role = NetSession.Role.CLIENT
	main.net.local_ops.clear()
	panel.click_at(at, true)
	check(main.net.local_ops.size() == 3 and inv.count_of(ore.item) == 3 * ore.count, "in a session: the three are asked for, and the host makes them")
	main.net.local_ops.clear()
	panel.click_at(at)
	check_eq(main.net.local_ops.size(), 1, "a plain click there: one")
	main.net.local_ops.clear()
	main.net.role = NetSession.Role.OFFLINE
	panel.click_at(at)
	check_eq(inv.count_of(ore.item), 2 * ore.count, "a click: one")
	# The mouse itself, with Shift and without.
	inv.add(ore.item, 2 * ore.count)
	await _mouse_click(at)
	check_eq(inv.count_of(ore.item), 3 * ore.count, "the mouse's click: one")
	await _mouse_click(at, true)
	check_eq(inv.count_of(ore.item), 0, "its Shift+click: the three left")
	# What the card says of it: offline alone (Main.open_crafting), and with the pad on an empty slot of the bag nothing of what its buttons do there.
	inv.add(ore.item, 4 * ore.count)
	main.hud.hover_at(Hud.NOWHERE)
	check(_tells_many(main.hud.card_now()), "the panel's card tells of Shift")
	# Shift held: how many now, and what they all take. The bag changing under it counts anew; let go, as before. The controller: how many alone.
	var one_line: String = "%s %d/%d" % [NamesKo.ingredient(ore), 4 * ore.count, ore.count]
	check(main.hud.card_now().says(one_line), "for one: %s" % one_line)
	_hold_shift(true)
	check(main.hud.card_now().says("Shift+클릭: 4회") and main.hud.card_now().says("%s %d/%d" % [NamesKo.ingredient(ore), 4 * ore.count, 4 * ore.count]), "Shift held: four, and the ore of four")
	var tried: Crafting.Batch = panel.batch_now()
	check(panel.batch_now() == tried, "tried once, not every frame")
	panel.selected = panel.recipes.find(Crafting.recipe(&"armor_t2"))
	check(panel.selected >= 0 and panel.batch_now() != tried and panel.batch_now().times == 0, "another row: its own")
	panel.selected = panel.recipes.find(r)
	inv.add(ore.item, ore.count)
	check(main.hud.card_now().says("Shift+클릭: 5회"), "more ore: five")
	inv.remove(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == ore.item), ore.count)
	check(main.hud.card_now().says("Shift+클릭: 4회"), "less again: four")
	main.net.role = NetSession.Role.CLIENT
	main.open_crafting(panel.station)
	panel.selected = panel.recipes.find(r)
	check(main.hud.card_now().says("Shift+클릭: 4회"), "in a session the same")
	main.net.role = NetSession.Role.OFFLINE
	main.open_crafting(panel.station)
	panel.selected = panel.recipes.find(r)
	_hold_shift(false)
	check(main.hud.card_now().says(one_line) and _tells_many(main.hud.card_now()), "let go: one's again")
	Pad.on = true
	check(main.hud.card_now().says("Shift+클릭: 4회") and main.hud.card_now().says(one_line), "a controller: how many, the materials of one")
	Pad.on = false
	main.hud.hover_at(Vector2(Hud.slot_origin(inv.size() - 1, inv.hotbar_size, main.hud.view_size())) + Vector2(8, 8))
	check(inv.stack_at(inv.size() - 1) == null and _tells_many(main.hud.card_now()), "the mouse on an empty slot: still")
	Pad.on = true
	check(not _tells_many(main.hud.card_now()) and not main.hud.card_now().says("Shift+클릭: 4회"), "the pad there: X is the slot's")
	Pad.on = false
	main.hud.hover_at(Hud.NOWHERE)
	main.net.role = NetSession.Role.CLIENT
	var anvil_at: Crafting.StationAt = panel.station
	main.open_crafting(anvil_at)
	panel.selected = panel.recipes.find(r)
	check(_tells_many(main.hud.card_now()), "told of in a session too")
	main.net.role = NetSession.Role.OFFLINE
	main.open_crafting(anvil_at)
	panel.selected = panel.recipes.find(r)
	# Shift with the key too; the armour's row one at a time.
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_ENTER
	key.pressed = true
	main._crafting_input(key)
	check_eq(inv.count_of(ore.item), 3 * ore.count, "Enter: one")
	key.physical_keycode = KEY_SPACE
	main._crafting_input(key)
	check_eq(inv.count_of(ore.item), 2 * ore.count, "Space: one")
	key.physical_keycode = KEY_ENTER
	key.shift_pressed = true
	main._crafting_input(key)
	check_eq(inv.count_of(ore.item), 0, "Shift+Enter: the two left")
	var armor: Crafting.Recipe = Crafting.recipe(&"armor_t2")
	for i: Crafting.Ingredient in armor.inputs:
		inv.add(i.item, 2 * i.count, maxi(i.grade, 0))
	had = main._pieces(armor.output)
	main.craft_many(panel.recipes.find(armor))
	check_eq(main._pieces(armor.output), had + 1, "an armour: one")
	# A bag filling up on the way: what fits, and the ore of the rest stays.
	inv.clear()
	inv.add(ore.item, 5 * ore.count)
	var free: int = -1
	for s: int in inv.size():
		if inv.stack_at(s) == null:
			inv.slots[s] = ItemStack.new(&"sword", 1, 0)
			free = s
	inv.slots[free] = ItemStack.new(r.output, ItemDB.get_def(r.output).stack_max - 2 * r.out_count, maxi(r.out_grade, 0))
	main.hud._refused_until = 0
	panel.refresh()
	panel.selected = panel.recipes.find(r)
	check(panel.batch_now().times == 2 and not panel.batch_now().spares, "room for two: foreseen")
	main.craft_many(panel.recipes.find(r))
	check(main.hud.refused_now().is_empty(), "two were made: not a word of the room for a third: %s" % main.hud.refused_now())
	check(inv.count_of(ore.item) == 3 * ore.count and inv.stack_at(free).room() == 0, "room for two: two (%d left)" % inv.count_of(ore.item))
	# At its own grade as long as that lasts; what would take the finer herbs is another press, which goes on with them.
	var potion: Crafting.Recipe = Crafting.recipes()[Crafting.recipes().find_custom(func(x: Crafting.Recipe) -> bool: return x.inputs[0].or_finer)]
	check(Crafting.makes_many(potion) and potion.allows(main.player.class_id()), "setup: %s" % potion.id)
	var table: Crafting.StationAt = Crafting.StationAt.new()
	table.kind = potion.station
	table.map = anvil_at.map
	table.rect = anvil_at.rect
	inv.clear()
	for i: Crafting.Ingredient in potion.inputs:
		inv.add(i.item, 2 * i.count, maxi(i.grade, 0))
	var herb: Crafting.Ingredient = potion.inputs[0]
	inv.add(herb.item, 5 * herb.count, ItemDB.Grade.FINE)
	main.close_crafting()
	main.open_crafting(table)
	main.craft_many(panel.recipes.find(potion))
	check(inv.count_of(potion.output) == 2 * potion.out_count and inv.count_of(herb.item, ItemDB.Grade.FINE) == 5 * herb.count,
		"two at its own grade, the finer herbs left: %d, %d" % [inv.count_of(potion.output), inv.count_of(herb.item, ItemDB.Grade.FINE)])
	main.craft_many(panel.recipes.find(potion))
	check(inv.count_of(potion.output) == 7 * potion.out_count and inv.count_of(herb.item) == 0, "pressed again: five out of the finer ones")
	# Where the herbs lie, in the bag (own grade, finer) and in the chest beside it (own grade), in herbs; how many are made and the finer ones left.
	var n: int = herb.count
	check(n > 1, "setup: %s takes several herbs" % potion.id)
	for row: Array[int] in [[n, 3 * n, 0, 1, 3 * n], [1, 3 * n - 1, 0, 3, 0], [0, 3 * n, 2 * n, 2, 3 * n], [0, 0, 3 * n, 3, 0]] as Array[Array]:
		inv.clear()
		var beside: WorldData.Chest = box([])
		if row[0] > 0:
			inv.add(herb.item, row[0], herb.grade)
		if row[1] > 0:
			inv.add(herb.item, row[1], ItemDB.Grade.FINE)
		if row[2] > 0:
			Storage.put_in(beside.slots, ItemStack.new(herb.item, row[2], herb.grade), row[2])
		for i: Crafting.Ingredient in potion.inputs.slice(1):
			if row[0] + row[1] > 0:
				inv.add(i.item, 5 * i.count, maxi(i.grade, 0))
			else:
				Storage.put_in(beside.slots, ItemStack.new(i.item, 5 * i.count, maxi(i.grade, 0)), 5 * i.count)
		panel.chests = [beside]
		main.hud._refused_until = 0
		panel.refresh()
		panel.selected = panel.recipes.find(potion)
		check(panel.batch_now().times == row[3] and panel.batch_now().spares == (row[4] > 0), "%s: %d foreseen" % [row, panel.batch_now().times])
		main.craft_many(panel.recipes.find(potion))
		check(inv.count_of(potion.output) == row[3] * potion.out_count and inv.count_of(herb.item, ItemDB.Grade.FINE) == row[4] and main.hud.refused_now().is_empty(),
			"%s: %d made, %d finer left, '%s'" % [row, inv.count_of(potion.output), inv.count_of(herb.item, ItemDB.Grade.FINE), main.hud.refused_now()])
		check(in_chest(beside, herb.item) == 0, "%s: the chest's herbs are used" % [row])
	# The cards with one row for both keys (_check_many): the pad on an empty slot takes that one away too.
	var tight: int = 0
	for x: Crafting.Recipe in Crafting.recipes():
		inv.clear()
		for i: Crafting.Ingredient in x.inputs:
			inv.add(i.item, i.count, maxi(i.grade, 0))
		if not x.allows(main.player.class_id()) or not InfoCard.of_recipe(x, main.player.class_id(), inv, null, null, main.player, [], true).says(NamesKo.hint("craft_or_many")):
			continue
		tight += 1
		table.kind = x.station
		main.close_crafting()
		main.open_crafting(table)
		panel.selected = panel.recipes.find(x)
		main.hud.hover_at(Hud.NOWHERE)
		check(_tells_many(main.hud.card_now()), "%s: told" % x.id)
		main.hud.hover_at(Vector2(Hud.slot_origin(inv.size() - 1, inv.hotbar_size, main.hud.view_size())) + Vector2(8, 8))
		Pad.on = true
		check(not _tells_many(main.hud.card_now()), "%s: the pad there: that row too" % x.id)
		Pad.on = false
	check(tight > 0, "setup: some card has one row for both")
	main.queue_free()
	await await_frames(1)


## Whether card `c` says that `n` of input `i` come out of a chest: after its name in one line, else in the next one alone.
static func _tells_stored(c: InfoCard.Content, i: Crafting.Ingredient, n: int) -> bool:
	var from: String = NamesKo.from_chests(n)
	var names: PackedStringArray = [NamesKo.ingredient(i)]
	for id: StringName in i.items():
		names.append(NamesKo.ingredient(Crafting.Ingredient.new(id, i.count, i.grade)))
	for k: int in c.blocks.size():
		for seg: Array in c.blocks[k]:
			var text: String = seg[0]
			for by: String in names:
				if text.begins_with(by + " ") and text.ends_with(" · " + from):
					return true
		var last: String = c.blocks[k][-1][0]
		for by: String in names:
			if last.begins_with(by + " ") and k + 1 < c.blocks.size() and c.blocks[k + 1].size() == 1 and c.blocks[k + 1][0][0] == from:
				return true
	return false


static func _tells_many(c: InfoCard.Content) -> bool:
	return c != null and (c.says(NamesKo.hint("craft_many")) or c.says(NamesKo.hint("craft_or_many")))


## A left click at view px `at` through the engine's input, as test_gear's.
func _mouse_click(at: Vector2, shift: bool = false) -> void:
	var w: Vector2 = Aim.view_margin(tree.root.size) + at * float(Aim.view_scale(tree.root.size))
	var m: InputEventMouseMotion = InputEventMouseMotion.new()
	m.position = w
	m.global_position = w
	Input.parse_input_event(m)
	for down: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.shift_pressed = shift
		e.pressed = down
		e.position = w
		e.global_position = w
		Input.parse_input_event(e)
		for i: int in 4:
			await tree.physics_frame


## A few ticks and looks of the HUD.
func _looks() -> void:
	for n: int in 4:
		await (Engine.get_main_loop() as SceneTree).physics_frame
		await await_frames(1)
