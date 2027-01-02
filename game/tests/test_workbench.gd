extends "res://tests/base_test.gd"
## M7a, the workbench chain (offline first; ○ gameplay-design §3.5, the slice's "2~3단계" ● game-concept §12; PROVISIONAL
## README "임시값" M7a): the recipes (Config.STATION_RECIPES as written out here: stations, inputs, outputs, anyone may craft
## them), the chain (each station is made at the one before it, the workbench by hand; unlock on first get opens it step
## by step), every recipe atomic (all inputs or nothing; no room = refused; exact counts after), smelting (1 ore -> 1
## ingot), the stations' reach for Tab (each footprint size), their placement (like the alchemy table: footprint, open
## floor, nobody's feet, not where players appear, not on a growing field, not on the altar or walls; the dungeon is fine),
## their pictures (FixtureView: footprint bottom edge, centred, the relic bench's flame), main.tscn (stations placed with a
## click, Tab at each opens its panel, Tab away from every station opens the hand recipes once a log was had, crafting the
## whole chain from logs and ore), a session (the host refuses the stations and every M7 recipe until M7c) and determinism
## (the same chain twice = the same inventory and world hash).

const SessionHostScript := preload("res://net/session_host.gd")
const TICK: float = 1.0 / 60.0

## Written out here on purpose (README "임시값" M7a 작업대 체인): output -> [station, count, {input: count}].
const WANT: Dictionary[StringName, Array] = {
	&"workbench": ["hand", 1, {&"log": 4}],
	&"planks": ["workbench", 2, {&"log": 1}],
	&"anvil": ["workbench", 1, {&"stone_a": 10, &"ore_iron": 2, &"planks": 2}],
	&"storage_chest": ["workbench", 1, {&"planks": 8, &"ingot_iron": 1}],
	&"ingot_copper": ["anvil", 1, {&"ore_copper": 1}],
	&"ingot_iron": ["anvil", 1, {&"ore_iron": 1}],
	&"sword_t1": ["anvil", 1, {&"ingot_iron": 2, &"planks": 1}],
	&"bow_t1": ["anvil", 1, {&"planks": 3, &"ingot_copper": 1}],
	&"holy_light_t1": ["anvil", 1, {&"ingot_copper": 2, &"ingot_iron": 1}],
	&"pickaxe_t1": ["anvil", 1, {&"ingot_iron": 2, &"planks": 2}],
	&"sickle_t1": ["anvil", 1, {&"ingot_iron": 1, &"ingot_copper": 1, &"planks": 1}],
	&"armor_t1": ["anvil", 1, {&"ingot_iron": 2, &"ingot_copper": 1}],
	&"hat_t1": ["anvil", 1, {&"ingot_iron": 1, &"ingot_copper": 1}],
	&"relic_bench": ["anvil", 1, {&"planks": 4, &"ingot_copper": 2, &"ingot_iron": 1}],
	&"torch": ["relic", 4, {&"ingot_copper": 1, &"planks": 1}],
}
## Station placeable -> footprint, written out.
const FOOTPRINTS: Dictionary[int, Vector2i] = {WorldData.PLACEABLE_WORKBENCH: Vector2i(3, 1),
	WorldData.PLACEABLE_ANVIL: Vector2i(2, 1), WorldData.PLACEABLE_RELIC: Vector2i(3, 1)}
const STATION_ITEM: Dictionary[int, StringName] = {WorldData.PLACEABLE_WORKBENCH: &"workbench",
	WorldData.PLACEABLE_ANVIL: &"anvil", WorldData.PLACEABLE_RELIC: &"relic_bench"}
const KIND_OF: Dictionary[int, StringName] = {WorldData.PLACEABLE_WORKBENCH: &"workbench",
	WorldData.PLACEABLE_ANVIL: &"anvil", WorldData.PLACEABLE_RELIC: &"relic"}
## 2-3: a picture this tall on its 16 px deep footprint leaves the head of a player (about 17 px) right behind it in sight.
const TALLEST: int = 30

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_recipes()
	_check_chain_unlocks()
	_check_atomic()
	_check_smelting()
	_check_reach()
	_check_placement()
	await _check_drawn()
	_check_pictures()
	await _check_main()
	_check_session()
	_check_determinism()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


static func inv_with(items: Array) -> Inventory:
	var inv: Inventory = Inventory.new()
	for e: Array in items:
		var id: StringName = e[0]
		var n: int = e[1]
		inv.add(id, n)
	return inv


static func inv_text(inv: Inventory) -> String:
	return "%s | sel %d | armor %s" % [inv.describe(), inv.selected, str(inv.armor)]


## M11b's rows: tests/test_collection.gd. 2-3's silver rows: tests/test_altar2.gd.
static func _is_m11b(r: Crafting.Recipe) -> bool:
	return r.id == Capture.SNARE or r.id == &"armor_rare" or r.id == &"ingot_silver" or String(r.id).ends_with("_t2")


## A class that may craft `r` (`other` unless it is a class's).
static func crafter(r: Crafting.Recipe, other: String) -> String:
	return r.classes[0] if not r.classes.is_empty() else other


## Every input of `r` (its count) into a fresh inventory (seen, so unlocked).
static func inv_for(r: Crafting.Recipe, times: int = 1) -> Inventory:
	var inv: Inventory = Inventory.new()
	for i: Crafting.Ingredient in r.inputs:
		inv.add(i.item, i.count * times)
	return inv


func _check_recipes() -> void:
	var chain: Array[Crafting.Recipe] = []
	for r: Crafting.Recipe in Crafting.recipes():
		# M7b's rows: test_building.gd. M12a: the altar upgrade (no item out): test_altar_tier.gd.
		if r.station != Crafting.ALCHEMY and not r.is_repair() and not _is_m7b(r) and not _is_m11b(r) and not r.is_upgrade() \
				and not r.enchants() and r.output != &"magic_circle" and not Dust.is_dust(r.output) \
				and not r.sets_fight() and not Meal.is_dish(r.output) and not r.forges and r.output != &"ingot_third":  # R89: test_element; a boss called back: test_boss2, the tomb's root: test_vow; the dishes: test_meal; the third dungeon's: test_third_gear
			chain.append(r)
	check_eq(chain.size(), WANT.size(), "M7a: %d chain recipes" % WANT.size())
	for r: Crafting.Recipe in chain:
		if not check(WANT.has(r.id), "known chain recipe %s" % r.id):
			continue
		var w: Array = WANT[r.id]
		check_eq(String(r.station), str(w[0]), "%s made at the %s" % [r.id, w[0]])
		check_eq(r.output, r.id, "%s makes itself" % r.id)
		check_eq(r.out_count, w[1], "%s makes %d" % [r.id, w[1]])
		check_eq(r.out_grade, ItemDB.Grade.NONE, "%s no grade" % r.id)
		var ins: Dictionary = w[2]
		check_eq(r.inputs.size(), ins.size(), "%s: %d inputs" % [r.id, ins.size()])
		for i: Crafting.Ingredient in r.inputs:
			check_eq(i.count, ins.get(i.item, -1), "%s: %s x%d" % [r.id, i.item, ins.get(i.item, -1)])
			check_eq(i.grade, -1, "%s: any grade of %s" % [r.id, i.item])
		check(r.classes.is_empty(), "%s: anyone (● §3.5 tier 1 anyone's at the anvil)" % r.id)
		for c: String in Config.CLASSES:
			check(r.allows(c), "%s allowed for %s" % [r.id, c])
		check(ItemDB.has(r.output), "%s output is an item" % r.id)
	# The chain: each station made at the one before it.
	check_eq(String(Crafting.recipe(&"workbench").station), "hand", "the workbench by hand")
	check_eq(String(Crafting.recipe(&"anvil").station), "workbench", "the anvil at the workbench")
	check_eq(String(Crafting.recipe(&"relic_bench").station), "anvil", "the relic bench at the anvil")
	for p: int in FOOTPRINTS:
		check_eq(Crafting.station_kind(p), KIND_OF[p], "%s is a station" % WorldData.PLACEABLE_NAMES[p])
		check_eq(WorldItems.footprint_of(p), FOOTPRINTS[p], "%s footprint" % WorldData.PLACEABLE_NAMES[p])
		check(WorldData.placeable_blocks(p), "%s blocks" % WorldData.PLACEABLE_NAMES[p])
		check_eq(ItemDB.get_def(STATION_ITEM[p]).place, p, "%s item puts it down" % STATION_ITEM[p])
	check(Crafting.station_kind(WorldData.PLACEABLE_CHEST).is_empty(), "the chest is no station")
	# Indices: the potions keep theirs (a CRAFT index of M6b).
	check_eq(Crafting.index_of(&"potion_poison_fine"), 5, "the potions keep their CRAFT indices")
	check_eq(Crafting.index_of(&"workbench"), 6, "the chain comes after them")
	check_eq(Crafting.recipes_for(Crafting.HAND).size(), 4, "four hand recipes (M7b: + the axe; the hoe and the watering can)")


## Unlock on first get (○ §3.5): nothing shows without its inputs; logs open the hand workbench, then planks; stone,
## iron ore and planks the anvil, the chest and the iron gear; copper the rest; so the chain opens step by step.
func _check_chain_unlocks() -> void:
	if not Config.RECIPES_UNLOCK_ON_FIRST_GET:
		note("RECIPES_UNLOCK_ON_FIRST_GET off: unlock steps not checked")
		return
	var inv: Inventory = Inventory.new()
	for k: StringName in [Crafting.HAND, Crafting.WORKBENCH, Crafting.ANVIL, Crafting.RELIC]:
		check_eq(Crafting.shown_recipes(k, inv).size(), 0, "empty inventory: nothing at %s" % k)
	inv.add(&"log", 1)
	check_eq(_ids(Crafting.shown_recipes(Crafting.HAND, inv)), [&"workbench"], "a log: the hand workbench")
	check_eq(_ids(Crafting.shown_recipes(Crafting.WORKBENCH, inv)), [&"planks"], "a log: planks at the workbench")
	inv.add(&"planks", 1)
	inv.add(&"stone_a", 1)
	check_eq(_ids(Crafting.shown_recipes(Crafting.WORKBENCH, inv)), [&"planks"], "no iron ore yet: no anvil")
	inv.add(&"ore_iron", 1)
	for had: String in ["iron ore", "its ingot too"]:  # an ore tells of its bar (Crafting.knows)
		check_eq(_ids(Crafting.shown_recipes(Crafting.WORKBENCH, inv)), [&"planks", &"anvil", &"storage_chest"], had + ": the anvil and the chest")
		check_eq(_ids(Crafting.shown_recipes(Crafting.ANVIL, inv)), [&"ingot_iron", &"sword_t1", &"pickaxe_t1"],
			had + " + planks: smelting iron, the sword and the pickaxe")
		inv.add(&"ingot_iron", 1)
	inv.add(&"ingot_copper", 1)
	check_eq(_ids(Crafting.shown_recipes(Crafting.ANVIL, inv)), [&"ingot_iron", &"sword_t1", &"bow_t1", &"holy_light_t1",
		&"pickaxe_t1", &"sickle_t1", &"armor_t1", &"hat_t1", &"relic_bench"], "copper ingots too: every anvil recipe but copper smelting")
	check_eq(_ids(Crafting.shown_recipes(Crafting.RELIC, inv)), [&"torch"], "the relic bench: the torch")
	inv.clear()
	check_eq(Crafting.shown_recipes(Crafting.ANVIL, inv).size(), 9, "the unlocks stay when the items are gone")


## The ids of `list` without the M7b build pieces and the tools made by hand (Config.BUILD_RECIPES, FARM_RECIPES: test_building.gd checks those): the
## M7a chain as this file wrote it out.
static func _ids(list: Array[Crafting.Recipe]) -> Array[StringName]:
	var out: Array[StringName] = []
	for r: Crafting.Recipe in list:
		if not _is_m7b(r):
			out.append(r.id)
	return out


static func _is_m7b(r: Crafting.Recipe) -> bool:
	for row: Array in Config.BUILD_RECIPES + Config.FARM_RECIPES:
		var out_item: StringName = row[1]
		if r.id == out_item:
			return true
	return false


## Every chain recipe: with its inputs exactly, it makes its output and takes every input (nothing else changes); one
## input short of any one = missing inputs, nothing changes; a full inventory whose inputs free no slot = no room.
func _check_atomic() -> void:
	for r: Crafting.Recipe in Crafting.recipes():
		if r.station == Crafting.ALCHEMY or r.is_repair() or r.is_upgrade() or r.sets_fight():
			continue  # M12a: the altar upgrade's all-or-nothing (no item out, the world's progress) is test_altar_tier.gd's
		var inv: Inventory = inv_for(r)
		inv.add(&"herb_clump", 3)  # something the recipe does not touch
		var o: Crafting.Outcome = Crafting.craft(r, crafter(r, "miner"), inv)
		check(o.ok(), "%s crafts from its inputs (%s)" % [r.id, o.why])
		for i: Crafting.Ingredient in r.inputs:
			check_eq(inv.count_of(i.item), 0 if i.item != r.output else r.out_count, "%s used every %s" % [r.id, i.item])
		check_eq(inv.count_of(r.output), r.out_count, "%s: %d out" % [r.id, r.out_count])
		check_eq(inv.count_of(&"herb_clump"), 3, "%s: nothing else touched" % r.id)
		var made: ItemStack = null
		for s: ItemStack in inv.slots:
			if s != null and s.id == r.output:
				made = s
		if made != null and made.max_durability() > 0:
			check_eq(made.durability, made.max_durability(), "%s comes out at full durability" % r.id)
		for short: Crafting.Ingredient in r.inputs:
			var inv2: Inventory = inv_for(r)
			for slot: int in range(inv2.size() - 1, -1, -1):
				var st: ItemStack = inv2.stack_at(slot)
				if st != null and st.id == short.item:
					inv2.remove(slot, 1)
					break
			var before: String = inv_text(inv2)
			var o2: Crafting.Outcome = Crafting.craft(r, crafter(r, "paladin"), inv2)
			check_eq(o2.why, Crafting.WHY_MISSING, "%s one %s short: missing inputs" % [r.id, short.item])
			check_eq(inv_text(inv2), before, "%s one %s short: nothing changed" % [r.id, short.item])
		# No room: every slot full; the inputs in full stacks that stay non-empty after the craft (no slot frees).
		var full: Inventory = Inventory.new()
		for i2: Crafting.Ingredient in r.inputs:
			full.add(i2.item, ItemDB.get_def(i2.item).stack_max)
		while full.free_slots() > 0:
			full.add(&"herb_clump", Config.STACK_GATHERABLE)
		var out_room: int = full.room_for(r.output)
		var before_full: String = inv_text(full)
		var o3: Crafting.Outcome = Crafting.craft(r, crafter(r, "cleric"), full)
		if out_room >= r.out_count or r.enchants() or r.forges:  # R89: the piece changes where it is
			check(o3.ok(), "%s: room in an output stack (%s)" % [r.id, o3.why])
		else:
			check_eq(o3.why, Crafting.WHY_NO_ROOM, "%s in a full inventory: no room" % r.id)
			check_eq(inv_text(full), before_full, "%s in a full inventory: nothing changed" % r.id)
	# Locked: the inputs never seen (a copy without `seen`).
	var r2: Crafting.Recipe = Crafting.recipe(&"sword_t1")
	var locked: Inventory = Crafting.copy_of(inv_for(r2))
	locked.seen.clear()
	check_eq(Crafting.craft(r2, "paladin", locked).why, Crafting.WHY_LOCKED if Config.RECIPES_UNLOCK_ON_FIRST_GET else "",
		"never had the ingots: locked")


## Smelting: one ore -> one ingot at the anvil, each kind its own; a stack of ten smelts one at a time.
func _check_smelting() -> void:
	var inv: Inventory = inv_with([[&"ore_copper", 10], [&"ore_iron", 3]])
	var cu: Crafting.Recipe = Crafting.recipe(&"ingot_copper")
	var fe: Crafting.Recipe = Crafting.recipe(&"ingot_iron")
	check_eq(String(cu.station), "anvil", "copper smelts at the anvil (no furnace)")
	for i: int in 10:
		check(Crafting.craft(cu, "archer", inv).ok(), "copper smelt %d" % (i + 1))
	check_eq(Crafting.craft(cu, "archer", inv).why, Crafting.WHY_MISSING, "the eleventh: out of ore")
	check_eq(inv.count_of(&"ingot_copper"), 10, "ten copper ingots")
	check_eq(inv.count_of(&"ore_copper"), 0, "no copper ore left")
	check_eq(inv.count_of(&"ore_iron"), 3, "the iron ore untouched")
	check(Crafting.craft(fe, "herbalist", inv).ok(), "iron smelts")
	check_eq([inv.count_of(&"ingot_iron"), inv.count_of(&"ore_iron")], [1, 2], "1 iron ore -> 1 iron ingot")


## Tab reach for every station (its footprint size): feet tiles within Config.STATION_REACH_TILES of the footprint (here:
## a written-out Chebyshev distance) find it, one more do not; between two stations the nearest; the hand "station".
func _check_reach() -> void:
	for p: int in FOOTPRINTS:
		var d: WorldData = WorldData.new(Vector2i(24, 18))
		var rect: Rect2i = Rect2i(Vector2i(10, 8), FOOTPRINTS[p])
		d.put_placeable(rect, p)
		var wrong: int = 0
		for y: int in range(2, 16):
			for x: int in range(2, 22):
				var c: Vector2i = Vector2i(x, y)
				if rect.has_point(c):
					continue
				var dx: int = maxi(maxi(rect.position.x - x, x - (rect.end.x - 1)), 0)
				var dy: int = maxi(maxi(rect.position.y - y, y - (rect.end.y - 1)), 0)
				var want: bool = maxi(dx, dy) <= Config.STATION_REACH_TILES
				var at: Crafting.StationAt = Crafting.station_near(d, Arena.spawn_feet(c))
				if (at != null) != want or (at != null and (at.kind != KIND_OF[p] or at.rect != rect)):
					wrong += 1
		check_eq(wrong, 0, "%s: reach over 20x14 tiles" % WorldData.PLACEABLE_NAMES[p])
		check(Crafting.still_at(d, Arena.spawn_feet(Vector2i(10, 10)), Crafting.station_near(d, Arena.spawn_feet(Vector2i(10, 10)))),
			"%s: still at it" % WorldData.PLACEABLE_NAMES[p])
	# Three stations in a row (different kinds touch): the nearest opens; a kind is found even when another is nearer.
	var row: WorldData = WorldData.new(Vector2i(24, 18))
	row.put_placeable(Rect2i(5, 8, 3, 1), WorldData.PLACEABLE_WORKBENCH)
	row.put_placeable(Rect2i(8, 8, 2, 1), WorldData.PLACEABLE_ANVIL)
	row.put_placeable(Rect2i(10, 8, 3, 1), WorldData.PLACEABLE_RELIC)
	check_eq(row.footprint_at(Vector2i(8, 8)), Rect2i(8, 8, 2, 1), "touching stations of other kinds keep their footprints")
	var feet: Vector2 = Arena.spawn_feet(Vector2i(9, 9))
	check_eq(Crafting.station_near(row, feet).kind, Crafting.ANVIL, "south of the anvil: the anvil's panel")
	check_eq(Crafting.station_near(row, Arena.spawn_feet(Vector2i(8, 9))).kind, Crafting.ANVIL,
		"right below the anvil, the workbench as near in tiles: the one stood against")
	check_eq(Crafting.station_near(row, Vector2(8 * Config.TILE, Arena.spawn_feet(Vector2i(8, 9)).y)).kind, Crafting.WORKBENCH,
		"between two as near to the px: the one whose footprint comes first")
	# An anvil put down right below the workbench, against a wall: each still has a tile that opens it.
	var tight: WorldData = WorldData.new(Vector2i(24, 18))
	tight.put_placeable(Rect2i(9, 8, 3, 1), WorldData.PLACEABLE_WORKBENCH)
	tight.put_placeable(Rect2i(10, 9, 2, 1), WorldData.PLACEABLE_ANVIL)
	for wx: int in 24:
		for wy: int in [10, 11]:
			tight.set_value(WorldData.Layer.WALL, Vector2i(wx, wy), 1)
	var opens: Dictionary[StringName, int] = {}
	for ty: int in range(4, 10):
		for tx: int in range(5, 16):
			var stand: Vector2 = Arena.spawn_feet(Vector2i(tx, ty))
			var got: Crafting.StationAt = Crafting.station_near(tight, stand) if Movement.can_stand(tight, stand) else null
			if got != null:
				opens[got.kind] = opens.get(got.kind, 0) + 1
	check(opens.has(Crafting.WORKBENCH) and opens.has(Crafting.ANVIL), "the anvil under the workbench by a wall: both open from somewhere (%s)" % opens)
	check_eq(Crafting.station_of_kind_near(row, feet, Crafting.WORKBENCH).rect, Rect2i(5, 8, 3, 1), "the workbench is in reach too")
	check_eq(Crafting.station_of_kind_near(row, feet, Crafting.RELIC).rect, Rect2i(10, 8, 3, 1), "and the relic bench")
	check(Crafting.station_of_kind_near(row, Arena.spawn_feet(Vector2i(20, 15)), Crafting.ANVIL) == null, "far: none")
	var hand: Crafting.StationAt = Crafting.station_of_kind_near(row, Arena.spawn_feet(Vector2i(20, 15)), Crafting.HAND)
	check(hand != null and hand.kind == Crafting.HAND and Crafting.still_at(row, Arena.spawn_feet(Vector2i(1, 1)), hand),
		"the hand station is wherever the player is")
	var other_map: WorldData = WorldData.new(Vector2i(8, 8))
	other_map.map_id = Config.MAP_DUNGEON
	check(not Crafting.still_at(other_map, Arena.spawn_feet(Vector2i(1, 1)), hand), "but not on another map")


## Placement of the stations (WorldItems.place, the alchemy table's rule): the footprint is the target tile's bottom
## row middle; on the map, open floor (no wall, placeable, growing thing, drop), nobody's feet, not where players appear
## (the altar's spawn slots, the arrival), not touching another of its kind (other kinds may touch); the dungeon is fine.
func _check_placement() -> void:
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var centre: Vector2 = data.altar_center_px()
	for p: int in FOOTPRINTS:
		var id: StringName = STATION_ITEM[p]
		# South of the altar, row 51 (inside the light, clear of the spawn slots).
		var c: Vector2i = Vector2i(63, 51)
		var feet: Vector2 = Arena.spawn_feet(c + Vector2i(0, 1))
		var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
		var inv: Inventory = inv_with([[id, 2]])
		var o: WorldItems.Outcome = WorldItems.place(d, feet, inv, 0, c)
		if not check(o.ok(), "%s placed south of the altar (%s)" % [id, o.why]):
			continue
		check_eq(o.edits.size(), FOOTPRINTS[p].x * FOOTPRINTS[p].y, "%s: one edit per footprint tile" % id)
		var rect: Rect2i = WorldItems.place_rect(p, c)
		check_eq(rect, Rect2i(Vector2i(c.x - FOOTPRINTS[p].x / 2, c.y), FOOTPRINTS[p]), "%s: the bottom row's middle is the target" % id)
		for e: EditLog.WorldEdit in o.edits:
			EditLog.apply_to_data(d, e)
		check_eq(inv.count_of(id), 1, "%s: one used" % id)
		check_eq(d.footprint_at(c), rect, "%s stands on its footprint" % id)
		# Touching another of its kind: refused; one tile apart: fine.
		var next_c: Vector2i = Vector2i(rect.end.x + FOOTPRINTS[p].x / 2, c.y)
		check_eq(WorldItems.place(d, Arena.spawn_feet(next_c + Vector2i(0, 1)), inv, 0, next_c).why, WorldItems.WHY_TOO_CLOSE,
			"%s touching another" % id)
		# On the altar, a wall (dungeon), a gatherable, a crop, a drop, someone's feet, a spawn slot.
		var on_altar: Vector2i = data.altar_rect.position + Vector2i(1, 2)
		check_eq(WorldItems.place(data, Arena.spawn_feet(on_altar + Vector2i(0, 1)), inv_with([[id, 1]]), 0, on_altar).why,
			WorldItems.WHY_NOT_OPEN, "%s on the altar" % id)
		var plants: Array[Vector2i] = WorldItems.gatherable_cells(data)
		var g: Vector2i = plants[0]
		check_eq(WorldItems.place(data, Arena.spawn_feet(g + Vector2i(0, 1)), inv_with([[id, 1]]), 0, g).why,
			WorldItems.WHY_NOT_OPEN, "%s on a gatherable" % id)
		var crop_d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
		crop_d.set_value(WorldData.Layer.FLOOR, c, Terrain.SOIL)
		crop_d.set_value(WorldData.Layer.VEGETATION, c, Farming.Field.new(Farming.KIND_HEALING, 2).value())
		check_eq(WorldItems.place(crop_d, feet, inv_with([[id, 1]]), 0, c).why, WorldItems.WHY_NOT_OPEN, "%s on a crop" % id)
		var dry_d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
		dry_d.set_value(WorldData.Layer.FLOOR, c, Terrain.SOIL)
		check(WorldItems.place(dry_d, feet, inv_with([[id, 1]]), 0, c).ok(), "%s on dry empty soil: fine (no crop)" % id)
		var drop_d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
		drop_d.drops[1] = WorldData.Drop.new(1, &"stone_a", 1, 0, c * Config.TILE + Vector2i(8, 8))
		check_eq(WorldItems.place(drop_d, feet, inv_with([[id, 1]]), 0, c).why, WorldItems.WHY_NOT_OPEN, "%s on a drop" % id)
		var body: Array[Vector2] = [Arena.spawn_feet(c)]
		check_eq(WorldItems.place(data, feet, inv_with([[id, 1]]), 0, c, body).why, WorldItems.WHY_BODY, "%s on someone" % id)
		# Every spawn slot: the footprints that cover its feet box are refused.
		var refused: int = 0
		var placed: int = 0
		for o_slot: Vector2i in Config.SPAWN_SLOTS:
			var spot: Vector2 = centre + Vector2(o_slot)
			var t: Vector2i = Aim.feet_cell(spot)
			for dx: int in range(-FOOTPRINTS[p].x, FOOTPRINTS[p].x + 1):
				var tc: Vector2i = t + Vector2i(dx, 0)
				var r: Rect2i = WorldItems.place_rect(p, tc)
				var px: Rect2 = Rect2(Vector2(r.position * Config.TILE), Vector2(r.size * Config.TILE))
				if not px.intersects(Movement.feet_box(spot)):
					continue
				var placer: Vector2 = Arena.spawn_feet(tc + Vector2i(0, 1))
				var oo: WorldItems.Outcome = WorldItems.place(data, placer, inv_with([[id, 1]]), 0, tc)
				if oo.why == WorldItems.WHY_RESERVED:
					refused += 1
				elif oo.ok():
					placed += 1
		check(refused > 0 and placed == 0, "%s never covers a spawn slot (%d refused, %d placed)" % [id, refused, placed])
	# The dungeon: open floor near the arrival is fine (stations work anywhere; only the chest needs the light).
	var dun: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var arrival: Vector2 = DungeonGen.arrival_below(DungeonGen.exit_rect(dun))
	var ok_any: bool = false
	for dy: int in range(1, 6):
		var t2: Vector2i = Aim.feet_cell(arrival) + Vector2i(0, dy)
		var placer2: Vector2 = Arena.spawn_feet(t2 + Vector2i(0, 1))
		if WorldItems.place(dun, placer2, inv_with([[&"anvil", 1]]), 0, t2).ok():
			ok_any = true
			break
	check(ok_any, "an anvil goes down in the dungeon")
	var wall: Vector2i = Vector2i(0, 0)
	check_eq(WorldItems.place(dun, Arena.spawn_feet(Vector2i(1, 2)), inv_with([[&"anvil", 1]]), 0, Vector2i(1, 1)).why,
		WorldItems.WHY_NOT_OPEN, "not into the dungeon's border wall (%s)" % wall)


## The pictures: each station on its footprint's bottom edge, centred, its opaque bottom row on the footprint's last
## pixel row (measured from the picture here, not FixtureView's constant), the relic bench's flame unshaded at (37, -4).
func _check_drawn() -> void:
	var world: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	world.auto_generate = false
	world.free_camera = false
	add_node(world)
	world.generate(Config.DEFAULT_SEED)
	await await_frames(1)
	var x: int = 59
	for p: int in [WorldData.PLACEABLE_WORKBENCH, WorldData.PLACEABLE_ANVIL, WorldData.PLACEABLE_RELIC]:
		var rect: Rect2i = Rect2i(Vector2i(x, 51), FOOTPRINTS[p])
		x += FOOTPRINTS[p].x
		for c: Vector2i in _tiles(rect):
			world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, p))
		var node: Node2D = world.fixtures.nodes.get(rect.position, null)
		if not check(node != null, "%s drawn" % WorldData.PLACEABLE_NAMES[p]):
			continue
		check_eq(node.position, FixtureView.foot_of(rect), "%s sorted at its footprint's bottom edge" % WorldData.PLACEABLE_NAMES[p])
		check(node.get_parent() == world.entities, "%s y-sorted with the characters" % WorldData.PLACEABLE_NAMES[p])
		var sprite: Sprite2D = node.get_node(^"Sprite") as Sprite2D
		var img: Image = LightGen.to_rgba8(sprite.texture.get_image())
		var bottom: int = -1
		for yy: int in img.get_height():
			for xx: int in img.get_width():
				if img.get_pixel(xx, yy).a8 >= 128:
					bottom = maxi(bottom, yy)
		var top_left: Vector2 = node.position + sprite.position
		check_eq(int(top_left.y) + bottom, rect.end.y * Config.TILE - 1, "%s: opaque bottom row on the footprint's last row" % WorldData.PLACEABLE_NAMES[p])
		check_eq(int(top_left.x) + img.get_width() / 2, rect.position.x * Config.TILE + rect.size.x * Config.TILE / 2,
			"%s: picture centred on the footprint" % WorldData.PLACEABLE_NAMES[p])
		var flame: Sprite2D = node.get_node_or_null(^"Flame") as Sprite2D
		if p == WorldData.PLACEABLE_RELIC:
			if check(flame != null, "the relic bench's candle burns"):
				check_eq(Vector2i(node.position + flame.position), Vector2i(top_left) + FixtureView.RELIC_FLAME_AT, "its flame at its place in the picture (on the wick: _check_pictures)")
				check(flame.material != null and (flame.material as CanvasItemMaterial).light_mode == CanvasItemMaterial.LIGHT_MODE_UNSHADED,
					"the flame unshaded")
				check_eq(flame.hframes, 5, "flame_small_v01: 5 frames")
		else:
			check(flame == null, "%s has no flame" % WorldData.PLACEABLE_NAMES[p])
	check_eq(world.fixtures.verify()["mismatches"], 0, "fixture view = data with three stations")
	check_eq(world.fixtures.verify()["fixtures"] - world.fixtures.verify()["trees"], 4, "three stations + the entrance (M7b: besides the trees)")


## 2-3 (● R70): the stations, the chest, the floor torch, the post and the sack: centred, the opaque
## bottom row on the footprint's last pixel row (the small ones: on the row FixtureView places them by), no wider than the footprint; the candle's flame
## sits on its wick; the post's lamp glows inside its glass; the open chest is the same box under a raised lid. None, the open chest too, is so
## tall that it hides a player right behind it (TALLEST).
func _check_pictures() -> void:
	var world: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	world.auto_generate = false
	world.free_camera = false
	add_node(world)
	world.generate(Config.DEFAULT_SEED)
	for p: int in FixtureView.FURNITURE_NAMES:
		var what: String = WorldData.PLACEABLE_NAMES[p]
		var rect: Rect2i = Rect2i(Vector2i(59, 51), WorldItems.place_rect(p, Vector2i(60, 51)).size)
		_put(world, rect, p)
		var node: Node2D = world.fixtures.nodes.get(rect.position, null)
		if not check(node != null, "%s drawn" % what):
			continue
		var sprite: Sprite2D = node.get_node(^"Sprite") as Sprite2D
		check_eq(sprite.texture, FixtureView.FABLE_FURNITURE[p], "%s: its picture" % what)
		var px: Rect2i = Rect2i(rect.position * Config.TILE, rect.size * Config.TILE)
		var box: Rect2i = LightGen.to_rgba8(sprite.texture.get_image()).get_used_rect()
		box.position += Vector2i(node.position + sprite.position)
		check_eq(box.end.y, px.end.y, "%s: opaque bottom row on the footprint's last row" % what)
		check(box.position.x >= px.position.x and box.end.x <= px.end.x, "%s: inside its footprint's width (%s in %s)" % [what, box, px])
		check_eq(node.position, FixtureView.foot_of(rect), "%s sorted by its foot" % what)
		check(box.size.y <= TALLEST, "%s: whoever stands behind it stays in sight (%d px tall)" % [what, box.size.y])
		if p == WorldData.PLACEABLE_RELIC:
			var flame: Sprite2D = node.get_node(^"Flame") as Sprite2D
			var base: Vector2i = Vector2i(flame.position - sprite.position) + Vector2i(1, FixtureView.SMALL_FLAME.get_height() - 1)
			var pic: Image = LightGen.to_rgba8(sprite.texture.get_image())
			check(pic.get_pixelv(base).a8 == 255 and pic.get_pixelv(base - Vector2i(0, 2)).a8 == 0, "the flame's base is in the candle's tip (%s)" % base)
		if p == WorldData.PLACEABLE_CHEST:
			world.fixtures.show_chest_open(rect)
			var open: Sprite2D = (world.fixtures.nodes[rect.position] as Node2D).get_node(^"Sprite") as Sprite2D
			check(open.texture == FixtureView.FABLE_CHEST_OPEN, "the open chest")
			var tall: int = LightGen.to_rgba8(FixtureView.FABLE_CHEST_OPEN.get_image()).get_used_rect().size.y
			check(tall <= TALLEST, "whoever opens the chest from behind stays in sight (%d px tall)" % tall)
			var a: Image = LightGen.to_rgba8(FixtureView.FABLE_FURNITURE[p].get_image())
			var b: Image = LightGen.to_rgba8(FixtureView.FABLE_CHEST_OPEN.get_image())
			var rows: Rect2i = Rect2i(0, FixtureView.FURNITURE_BOTTOM_ROW - 11, a.get_width(), 12)
			check(a.get_size() == b.get_size() and a.get_region(rows).get_data() == b.get_region(rows).get_data(), "its box is the shut chest's, pixel for pixel")
			world.fixtures.show_chest_open(Rect2i())
			open = (world.fixtures.nodes[rect.position] as Node2D).get_node(^"Sprite") as Sprite2D
			check(open.texture == FixtureView.FABLE_FURNITURE[p], "shut again")
		_put(world, rect, WorldData.PLACEABLE_NONE)
	# R83 (dungeon1-11): the torch put down is a floor torch with the wall torch's flame on its head, no more the hand lantern
	var tc: Vector2i = Vector2i(60, 51)
	_put(world, Rect2i(tc, Vector2i.ONE), WorldData.PLACEABLE_TORCH)
	var torch: Node2D = world.fixtures.nodes.get(tc, null)
	if check(torch != null, "the torch drawn"):
		var ts: Sprite2D = torch.get_node(^"Sprite") as Sprite2D
		var tf: Sprite2D = torch.get_node_or_null(^"Flame") as Sprite2D
		check(ts.texture == FixtureView.FABLE_FLOOR_TORCH and tf != null and tf.texture == FixtureView.FLAME, "the floor torch and its flame")
		var pic: Image = LightGen.to_rgba8(ts.texture.get_image())
		var head: Vector2i = Vector2i(tf.position - ts.position) + Vector2i(4, FixtureView.FLAME.get_height() - 1)
		check(pic.get_pixelv(head).a8 == 255 and pic.get_pixelv(head - Vector2i(0, 3)).a8 == 0, "the flame stands on its head (%s)" % head)
		check(pic.get_used_rect().size.y <= TALLEST and world.fixtures.light_nodes.has(tc), "low enough, and lit")
		_put(world, Rect2i(tc, Vector2i.ONE), WorldData.PLACEABLE_NONE)
		check(not world.fixtures.nodes.has(tc), "taken back, gone")
	check_eq(world.fixtures.verify()["mismatches"], 0, "fixture view = data")
	for row: Array in [[FixtureView.FABLE_FLOOR_TORCH, Vector2(24, 24), FixtureView.FLOOR_TORCH_BOTTOM_ROW],
			[FixtureView.FABLE_POST, Vector2(32, 48), FixtureView.POST_BOTTOM_ROW], [FixtureView.FABLE_SACK, Vector2(24, 24), FixtureView.SACK_BOTTOM_ROW],
			[FixtureView.LOAD, Vector2(24, 48), FixtureView.LOAD_FOOT_AT.y]]:
		var tex: Texture2D = row[0]
		check_eq(tex.get_size(), row[1], "%s: its canvas" % tex.resource_path.get_file())
		check_eq(LightGen.to_rgba8(tex.get_image()).get_used_rect().end.y - 1, row[2], "%s: its bottom row" % tex.resource_path.get_file())
	var lit: int = LightGen.count_opaque(LightGen.to_rgba8(FixtureView.post_glow_texture().get_image()))
	check(lit >= 20 and lit <= 80, "the lamp's glass glows (%d px)" % lit)


func _put(world: GameWorld, rect: Rect2i, p: int) -> void:
	for c: Vector2i in _tiles(rect):
		world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, p))


static func _tiles(rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			out.append(Vector2i(x, y))
	return out


## main.tscn offline: from logs to the gear. Tab away from stations: the inventory until a log was had, then the hand
## panel; the workbench by hand, put down with a click; planks and the anvil there (Tab at it); ingots, a sword and the
## relic bench at the anvil; a torch at the relic bench.
func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	var p: Player = main.player
	if not check(p != null and p.gear_on, "main has an offline player with gear on"):
		return
	p.local_input = false
	main.arenas[Config.MAP_SURFACE].spawning = false
	main.toggle_tab()
	check(main.hud.open and not main.crafting_open(), "Tab with nothing: the inventory")
	main.toggle_tab()
	check(not main.hud.open and not main.crafting_open(), "Tab again: closed")
	main.toggle_hand()
	check(not main.crafting_open() and not main.hud.open, "C with no hand recipe unlocked: nothing opens")
	p.inventory.add(&"log", 9)
	p.inventory.add(&"stone_a", 10)
	p.inventory.add(&"ore_iron", 6)
	main._note_new_recipes(p.inventory)  # as every tick does
	# M7-fix (PROVISIONAL README "M7-fix 손 제작 창"): Tab stays the inventory away from stations (the player walks), the
	# hand recipes have their own key C (Main.toggle_hand).
	main.toggle_tab()
	check(main.hud.open and not main.crafting_open() and not p.ui_locked,
		"Tab with hand recipes unlocked, away from stations: the inventory alone, still walking (M2a)")
	main.toggle_tab()
	check(not main.hud.open and not main.crafting_open(), "Tab again: closed")
	main.toggle_hand()
	if not check(main.crafting_open() and main.hud.crafting.station.kind == Crafting.HAND and p.ui_locked and main.hud.open,
			"C: the hand recipes with the inventory (standing)"):
		return
	check_eq(_ids(main.hud.crafting.recipes), [&"workbench"], "one hand row: the workbench")
	main.craft_row(0)
	check_eq(p.inventory.count_of(&"workbench"), 1, "crafted the workbench by hand")
	check_eq(p.inventory.count_of(&"log"), 5, "four logs used")
	main.toggle_tab()
	check(not main.crafting_open() and not p.ui_locked, "Tab closes the hand panel")
	main.toggle_hand()
	check(main.crafting_open() and main.hud.crafting.station.kind == Crafting.HAND, "C again: the hand panel")
	main.toggle_hand()
	check(not main.crafting_open() and not main.hud.open and not p.ui_locked, "C closes it")
	# Put the workbench down south of the player at (60, 51).
	_place(main, p, &"workbench", Vector2i(60, 51))
	check_eq(main.world.data.footprints(WorldData.PLACEABLE_WORKBENCH).size(), 1, "a click put the workbench down")
	main.toggle_tab()
	if not check(main.crafting_open() and main.hud.crafting.station.kind == Crafting.WORKBENCH, "Tab at it: the workbench panel"):
		return
	check_eq(_ids(main.hud.crafting.recipes), [&"planks"], "planks only (the anvil needs planks had)")
	for i: int in 4:
		main.craft_row(0)
	check_eq(p.inventory.count_of(&"planks"), 8, "four logs -> eight planks")
	check_eq(_ids(main.hud.crafting.recipes), [&"planks", &"anvil", &"storage_chest"], "the anvil and the chest (stone, iron ore, planks)")
	main.craft_row(1)
	check_eq(p.inventory.count_of(&"anvil"), 1, "the anvil made at the workbench")
	main._note_new_recipes(p.inventory)
	check([&"anvil", &"storage_chest"].all(func(id: StringName) -> bool: return main.fresh_rows.has(Crafting.recipe(id))), "what the planks opened is new while the window is open")
	main.toggle_tab()
	check_eq(main._station_prompt(Crafting.WORKBENCH, p), NamesKo.station_prompt(Crafting.WORKBENCH), "and known when it closes")
	_place(main, p, &"anvil", Vector2i(63, 51))
	check_eq(main.world.data.footprints(WorldData.PLACEABLE_ANVIL).size(), 1, "the anvil down next to the workbench")
	main.toggle_tab()
	if not check(main.crafting_open() and main.hud.crafting.station.kind == Crafting.ANVIL, "Tab nearer the anvil: its panel"):
		return
	p.inventory.add(&"ore_copper", 4)
	main._note_new_recipes(p.inventory)
	check(main.hud.crafting.fresh == main.fresh_rows and main.fresh_rows.count(Crafting.ANVIL) > 0 and main.hud.crafting._glows.size() == main.fresh_rows.count(Crafting.ANVIL),
		"what the copper opened at the anvil glows in its window")
	# Smelt four iron, four copper.
	for i: int in 4:
		main.craft_row(_ids(main.hud.crafting.recipes).find(&"ingot_iron"))
	for i: int in 4:
		main.craft_row(_ids(main.hud.crafting.recipes).find(&"ingot_copper"))
	check_eq([p.inventory.count_of(&"ingot_iron"), p.inventory.count_of(&"ingot_copper")], [4, 4], "smelted at the anvil")
	main._note_new_recipes(p.inventory)
	check_eq(main._station_prompt(Crafting.WORKBENCH, p), NamesKo.station_prompt(Crafting.WORKBENCH), "the workbench says nothing again at the bar: he had the chest in view there")
	main.craft_row(_ids(main.hud.crafting.recipes).find(&"sword_t1"))
	check_eq(p.inventory.count_of(&"sword_t1"), 1, "a tier-1 sword at the anvil (any class: a paladin here)")
	await _check_pin(main, p)
	main.craft_row(_ids(main.hud.crafting.recipes).find(&"relic_bench"))
	check_eq(p.inventory.count_of(&"relic_bench"), 1, "the relic bench at the anvil")
	main.toggle_tab()
	_place(main, p, &"relic_bench", Vector2i(66, 51))
	check_eq(main.world.data.footprints(WorldData.PLACEABLE_RELIC).size(), 1, "the relic bench down: three stations in a row")
	main.toggle_tab()
	if check(main.crafting_open() and main.hud.crafting.station.kind == Crafting.RELIC, "Tab at the relic bench: its panel"):
		main.craft_row(0)
		check_eq(p.inventory.count_of(&"torch"), 4 + Config.START_TORCHES, "four torches at the relic bench (and R82's start torches)")
	main.toggle_tab()
	check_eq(main.world.fixtures.verify()["mismatches"], 0, "the stations drawn = data")


## A recipe kept on the screen (Hud.pin_row) at the open anvil: one at a time, what is short in the top middle once the panel is closed, told once
## when the last of it came, gone when it is made. One iron ingot and copper are held.
func _check_pin(main: Main, p: Player) -> void:
	var hud: Hud = main.hud
	p.inventory.remove(p.inventory.slots.find_custom(func(st: ItemStack) -> bool: return st != null and st.id == &"ingot_iron"), 1)
	var drop: InputEventAction = InputEventAction.new()
	drop.action = &"drop"
	drop.pressed = true
	hud.crafting.selected = _ids(hud.crafting.recipes).find(&"sword_t1")
	check_eq(hud.crafting.pin_hint(), NamesKo.hint("pin"), "the header says how")
	main._crafting_input(drop)
	check_eq(hud.pinned, Crafting.recipe(&"sword_t1"), "the put-down key keeps the selected row")
	check_eq(hud.crafting.pin_hint(), NamesKo.hint("unpin"), "and how it goes")
	for words: String in ["pin", "unpin"]:
		check(hud.crafting.panel_rect().end.x - CraftingPanel.PAD - CraftingPanel.NAME_PAD_RIGHT - UiText.width(NamesKo.hint(words))
			> hud.crafting.header_icon_at().x + Hud.SLOT + 2 + UiText.width(NamesKo.station(Crafting.ANVIL)) + Hud.GAP, "'%s' fits the anvil's header" % words)
	hud.crafting.pin_requested.emit(_ids(hud.crafting.recipes).find(&"armor_t1"))
	check(hud.pinned == Crafting.recipe(&"armor_t1") and hud.crafting.pinned == hud.pinned, "a right click another: one at a time")
	check(not Hud.can_pin(Crafting.recipe(&"repair_sword_t1"), "paladin") and not Hud.can_pin(null, "paladin")
		and not Hud.can_pin(Crafting.recipe(&"snare"), "paladin") and Hud.can_pin(Crafting.recipe(&"snare"), "archer"),
		"not a repair, nor what the class cannot make")
	check(not Hud.can_pin(Crafting.recipe(Config.CALL_LEADER), "paladin"), "nor a boss's call")
	check(hud.pin_line().is_empty(), "not over the panel")
	main.toggle_tab()
	check_eq(hud.pin_line(), PackedStringArray([NamesKo.item(&"armor_t1") + ":", "%s 1/2" % NamesKo.item(&"ingot_iron")]), "closed: only what is short")
	var w: int = 120
	check(not hud.next_step_shown() or hud.pin_at(w).y >= hud.next_step_at(w).y + UiText.LINE, "under the next step")
	p.inventory.add(&"ingot_iron", 2)
	for i: int in 2:
		hud._watch_pin()
	var told: int = 0
	for text: String in hud._note_texts:
		told += int(text == NamesKo.pin_ready(hud.pinned))
	check_eq(told, 1, "the last of it came: said once")
	check_eq(hud.pin_line()[1], "모루에서 만들 수 있음", "then where it is made")
	p.inventory.remove(p.inventory.slots.find_custom(func(st: ItemStack) -> bool: return st != null and st.id == &"ingot_iron"), 2)
	hud._watch_pin()
	hud._note_texts.clear()
	hud._note_until.clear()
	p.inventory.add(&"ingot_iron", 2)
	hud._watch_pin()
	check(hud._note_texts.has(NamesKo.pin_ready(hud.pinned)), "some used and come again: said again")
	# One of its kind had elsewhere, or taken off at the panel, is not made; made is seen with the panel closed too (a session's late answer).
	p.inventory.wear(ItemStack.new(&"armor_t1", 1, 0))
	hud._watch_pin()
	main.toggle_tab()
	Gear.unequip(p.inventory)
	hud._watch_pin()
	check(hud.pinned != null, "an armour taken off at the open panel: still kept")
	main.close_crafting()
	Crafting.craft(hud.pinned, "paladin", p.inventory)
	hud._watch_pin()
	check(p.inventory.count_of(&"armor_t1") == 2 and hud.pinned == null and hud.crafting.pinned == null, "made: kept no more")
	main.toggle_tab()
	# The header's words fit at every station.
	var c: CraftingPanel = CraftingPanel.new()
	add_node(c)
	c.inventory = Inventory.new()
	for kind: StringName in NamesKo.STATIONS:
		c.station = Crafting.StationAt.new()
		c.station.kind = kind
		for words: String in ["pin", "unpin"]:
			check(c.panel_rect().end.x - CraftingPanel.PAD - CraftingPanel.NAME_PAD_RIGHT - UiText.width(NamesKo.hint(words))
				> c.header_icon_at().x + Hud.SLOT + 2 + UiText.width(NamesKo.station(kind)) + Hud.GAP, "'%s' fits %s's header" % [words, kind])
		var view: Vector2i = Vector2i(480, 270)
		var rows: Array[Crafting.Recipe] = Crafting.recipes_for(kind)
		c.recipes.assign(rows)
		var over: Rect2i = CraftingPanel.panel_rect_for(view, rows.size(), c.inputs_max(), c.panel_rect().size.x)
		c.recipes.clear()
		for i: int in Config.INVENTORY_SLOTS:
			var slot: Rect2i = Rect2i(Hud.slot_origin(i, Config.HOTBAR_SLOTS, view), Vector2i(Hud.SLOT, Hud.SLOT))
			if over.intersects(slot):
				fail("%s's panel %s, as wide as its header, lies over the bag's slot %d %s" % [kind, over, i, slot])
				break
	c.free()
	# Every line fits the middle, whatever is short.
	var none: Inventory = Inventory.new()
	for r: Crafting.Recipe in Crafting.recipes():
		if r.is_repair() or r.enchants():
			continue
		var long: int = UiText.width(NamesKo.recipe_label(r) + ":") + Config.PROMPT_KEY_GAP + maxi(UiText.width(NamesKo.pin_short(r, none)), UiText.width(NamesKo.pin_where(r)))
		check(long + 2 * Hud.NEXT_STEP_PAD <= 300, "%s's line fits between the bars and the clock: %d px" % [r.id, long])


## Selects `id` in the hotbar, walks the player to the tile south of `target` and clicks on `target`.
func _place(main: Main, p: Player, id: StringName, target: Vector2i) -> void:
	for i: int in p.inventory.hotbar_size:
		if p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == id:
			p.inventory.select(i)
	p.teleport(Arena.spawn_feet(target + Vector2i(0, 1)))
	p.begin_tick()
	p.tick_controls(Vector2i.ZERO, Vector2(target * Config.TILE) + Vector2(8, 8), true, true, true, TICK)
	main.step_combat(TICK)


## A session (M7c, changed on purpose: M7a's host refused the stations, the chest and every M7 recipe): the host places the
## three stations and the chest with the offline rules (three edits each, the chest north of the altar in the light) and
## smelts at the anvil it placed (a CRAFT of the chain).
func _check_session() -> void:
	var world: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	world.auto_generate = false
	world.free_camera = false
	add_node(world)
	world.generate(Config.DEFAULT_SEED)
	var s: NetSession = NetSession.new()
	s.name = &"WorkbenchTestNet"
	add_node(s)
	s.world = world
	s.options = CliOptions.new()
	s.role = NetSession.Role.HOST
	var host: SessionHost = SessionHostScript.new(s)
	s.host = host
	var start: Vector2 = Arena.spawn_feet(Vector2i(63, 52))
	var m: NetMember = s.add_member(2, 7, "miner", start, RigData.Dir.NORTH)
	m.gate = InputGate.new()
	var seq: int = 1
	var spots: Array[Array] = [[&"workbench", Vector2i(60, 51), Vector2i(60, 52)], [&"anvil", Vector2i(63, 51), Vector2i(63, 52)],
		[&"relic_bench", Vector2i(66, 51), Vector2i(66, 52)], [&"storage_chest", Vector2i(63, 44), Vector2i(63, 43)]]
	for spot: Array in spots:
		var id: StringName = spot[0]
		var at: Vector2i = spot[1]
		var feet: Vector2i = spot[2]
		m.player.teleport(Arena.spawn_feet(feet))
		m.player.inventory.clear()
		m.player.inventory.add(id, 1)
		var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(seq, Vector2i.ZERO)
		seq += 1
		f.op = NetProtocol.Op.USE
		f.slot = 0
		f.cell = at
		f.map = Config.MAP_SURFACE
		m.player.begin_tick()
		host.run_frame(m, f)
		check_eq(m.player.inventory.count_of(id), 0, "%s placed by the host (refusals %s)" % [id, m.ops_refused])
		for t: int in Config.NET_OP_INTERVAL_TICKS:
			m.refill_ops()  # the host's ticks between two requests
	check_eq(s.log_for(Config.MAP_SURFACE).size(), 11, "one edit per footprint tile on the host's map (3 + 2 + 3 + 3)")
	check_eq(world.data.footprints(WorldData.PLACEABLE_CHEST).size(), 1, "the chest stands in the light")
	m.player.teleport(start)
	m.player.inventory.clear()
	m.player.inventory.add(&"ore_iron", 5)
	var c: NetProtocol.InputFrame = NetProtocol.InputFrame.new(seq, Vector2i.ZERO)
	seq += 1
	c.op = NetProtocol.Op.CRAFT
	c.recipe = Crafting.index_of(&"ingot_iron")
	c.map = Config.MAP_SURFACE
	for t: int in Config.NET_OP_INTERVAL_TICKS:
		m.refill_ops()
	m.player.begin_tick()
	c.seq = seq
	host.run_frame(m, c)
	check_eq(m.player.inventory.count_of(&"ingot_iron"), 1, "smelted at the anvil the host placed (M7c)")
	check_eq(m.player.inventory.count_of(&"ore_iron"), 4, "one ore used")
	check(m.inventory_dirty, "the owner gets its inventory")


## The same chain twice (fresh worlds and inventories): the same inventory text and world hash after each step.
func _check_determinism() -> void:
	var runs: Array[PackedStringArray] = []
	for run_i: int in 2:
		var out: PackedStringArray = []
		var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
		var inv: Inventory = inv_with([[&"log", 12], [&"stone_a", 10], [&"ore_iron", 8], [&"ore_copper", 6]])
		for id: StringName in [&"workbench", &"planks", &"planks", &"planks", &"anvil", &"ingot_iron", &"ingot_iron",
				&"ingot_iron", &"ingot_copper", &"ingot_copper", &"sword_t1", &"bow_t1", &"relic_bench", &"torch"]:
			var o: Crafting.Outcome = Crafting.craft(Crafting.recipe(id), "archer", inv)
			out.append("%s:%s:%s" % [id, o.why, inv.describe()])
		var feet: Vector2 = Arena.spawn_feet(Vector2i(60, 52))
		var placed: WorldItems.Outcome = WorldItems.place(data, feet, inv_with([[&"workbench", 1]]), 0, Vector2i(60, 51))
		for e: EditLog.WorldEdit in placed.edits:
			EditLog.apply_to_data(data, e)
		out.append(data.content_hash())
		runs.append(out)
	check_eq(runs[0], runs[1], "the same chain twice: the same steps, inventories and world hash")
	check(runs[0][runs[0].size() - 1] != SurfaceGen.generate(Config.DEFAULT_SEED).content_hash(), "the placed workbench is in the hash")
