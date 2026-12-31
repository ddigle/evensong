extends "res://tests/base_test.gd"
## M7b, building (offline first; ● gameplay-design §3.0 R11 anyone builds, §3.3 R37 a built wall is the wall layer above the
## floor, stone only; the rest PROVISIONAL README "임시값" M7b): the WALL layer's built kinds (what blocks, what is a wall,
## the open door), the pieces and their recipes (written out here), the cost inside / outside the light (every tile around
## the altar against a "four corners in the radius" written out here), every placement rule (open ground, pieces, fixtures,
## the altar, the entrance, trees, fields, plants, drops, bodies, heretics, spots where players appear, faces that would cover
## something, doors' open ground below, the dungeon's walls and faces, vertical runs), sealing (a ring around the altar
## closed by a wall is refused, by a door allowed; the entrance's arrival; a station closing a ring; the altar put down in a
## closed ring), collision (walls, faces, doors, floors, slides) and the prediction against the host's walk among walls and
## doors, heretics (sight and the chase stop at walls, a closed door is a wall to them), shots, taking down (any piece, the
## refund, dungeon walls are mined, a full inventory), doors (F, the face tile, the doorway), mining (built pieces are not
## mined; the miner's 3x3 skips them), fields (no tilling a floor piece), the altar move, the build view (masks, faces,
## dots, doors, floors) and main.tscn (clicks, right-click, F, the ghost), a session (refused), determinism.
## M7-rf (the human's decision of 2026-10-26: floor pieces on the floor side, WorldData.Layer.FLOOR_PIECE): the retired wall
## kind 6, a wall or a door on a floor piece (and a floor piece under one refused: PROVISIONAL "lay the floor first"), the
## top piece taken down first (each its own piece back, a full inventory's drops), what else stands on a floor piece,
## purification under one, the dungeon, the content hash (generated worlds as before), the snapshot (seven layers), the
## build view (a wall on a floor piece, the map's last piece taken up redraws) and main.tscn (floor, wall on it, two
## right-clicks). M7-rf review: "lay the floor first" on a wall's face tile and a door's doorway too, nothing comes down
## where a placeable that is no build piece stands on a floor piece (PROVISIONAL "something stands on it"), the provisional
## switch turned on (Building.floor_under_wall), the session's DEMOLISH naming the piece seen on top.

const SessionHostScript := preload("res://net/session_host.gd")
const TICK: float = 1.0 / 60.0
const UP: Vector2i = Vector2i(0, -1)
const DOWN: Vector2i = Vector2i(0, 1)

## Written out here on purpose (README "임시값" M7b 건설 조각): output -> [station, count, {input: count}].
const RECIPES: Dictionary[StringName, Array] = {
	&"stone_wall": ["workbench", 2, {&"stone_a": 2}],
	&"door": ["workbench", 1, {&"planks": 3, &"stone_a": 2}],
	&"stone_floor": ["workbench", 4, {&"stone_a": 2}],
	&"lantern": ["workbench", 1, {&"planks": 2, &"stone_a": 1}],
	&"axe": ["hand", 1, {&"stone_a": 2}],
	&"hoe": ["hand", 1, {&"stone_a": 1, &"log": 1}],
	&"watering_can": ["hand", 1, {&"stone_a": 1, &"log": 2}],
}

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_kinds()
	_check_recipes()
	_check_cost()
	_check_rules()
	_check_dungeon_rules()
	_check_sealing()
	_check_collision()
	_check_prediction()
	_check_heretics_and_shots()
	_check_demolish()
	_check_doors()
	_check_mining()
	_check_fields_and_altar()
	_check_floor_layer()
	_check_floor_under_wall_on()
	await _check_view()
	await _check_view_chunks()
	_check_sheet()
	await _check_main()
	_check_session()
	_check_determinism()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


## A 24x20 surface with no altar, no entrance, all grass (pure rule checks).
static func _plain(size: Vector2i = Vector2i(24, 20)) -> WorldData:
	var d: WorldData = WorldData.new(size)
	d.map_id = Config.MAP_SURFACE
	return d


static func inv_with(items: Array) -> Inventory:
	var inv: Inventory = Inventory.new()
	for pair: Array in items:
		var id: StringName = pair[0]
		var n: int = pair[1]
		inv.add(id, n)
	return inv


static func apply(data: WorldData, edits: Array[EditLog.WorldEdit]) -> void:
	for e: EditLog.WorldEdit in edits:
		EditLog.apply_to_data(data, e)


static func put(data: WorldData, c: Vector2i, kind: int) -> void:
	data.set_value(WorldData.Layer.WALL, c, Walls.pack(kind, 0))


## M7-rf: a stone floor piece on tile `c` (the FLOOR_PIECE layer; `on` false takes it up), past the rules.
static func lay(data: WorldData, c: Vector2i, on_tile: bool = true) -> void:
	data.set_value(WorldData.Layer.FLOOR_PIECE, c, WorldData.FLOOR_PIECE_STONE if on_tile else WorldData.FLOOR_PIECE_NONE)


## Feet standing on tile `c` (low in the tile, like an arrival point).
static func on(c: Vector2i) -> Vector2:
	return Arena.spawn_feet(c)


## The seed's surface with its trees taken away (open ground to build on).
static func _seed_world() -> WorldData:
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	for c: Vector2i in Forest.tree_cells(d):
		d.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_NONE)
	return d


# --- the kinds ---------------------------------------------------------------------------------------

func _check_kinds() -> void:
	var d: WorldData = _plain()
	put(d, Vector2i(2, 2), Walls.KIND_STONE)
	put(d, Vector2i(5, 2), Walls.KIND_DOOR)
	put(d, Vector2i(8, 2), Walls.KIND_DOOR_OPEN)
	lay(d, Vector2i(11, 2))
	put(d, Vector2i(14, 2), Walls.KIND_ROCK)
	# M7-rf: kind 6 (M7b's floor piece in the WALL byte) is retired; the other numbers stay.
	check_eq(Walls.KIND_NAMES, PackedStringArray(["none", "rock", "bedrock", "stone", "door", "door_open"]), "kind names (6 retired)")
	check_eq([Walls.KIND_ROCK, Walls.KIND_BEDROCK, Walls.KIND_STONE, Walls.KIND_DOOR, Walls.KIND_DOOR_OPEN], [1, 2, 3, 4, 5],
		"the kept kinds keep their numbers")
	check_eq(WorldData.LAYER_NAMES, PackedStringArray(["floor", "wall", "ore", "vegetation", "corruption", "placeable",
		"floor_piece"]), "M7-rf: the seventh layer, the floor's built half")
	check_eq([WorldData.Layer.FLOOR_PIECE, WorldData.LAYER_COUNT, WorldData.HASH_LAYERS], [6, 7, 6], "its index, the count, hashed")
	# [tile, is_wall, is_built, is_natural, blocks, face below blocks, hardness unbreakable]
	for row: Array in [[Vector2i(2, 2), true, true, false, true, true, true], [Vector2i(5, 2), true, true, false, true, true, true],
			[Vector2i(8, 2), true, true, false, false, false, true], [Vector2i(11, 2), false, false, false, false, false, false],
			[Vector2i(14, 2), true, false, true, true, true, false]]:
		var c: Vector2i = row[0]
		var name: String = Walls.KIND_NAMES[Walls.kind_at(d, c)] if not d.has_floor_piece(c) else "floor piece"
		check_eq(Walls.is_wall(d, c), row[1], "%s is a wall" % name)
		check_eq(Walls.is_built(d, c), row[2], "%s is built" % name)
		check_eq(Walls.is_natural(d, c), row[3], "%s is natural" % name)
		check_eq(Walls.blocks(d, c), row[4], "%s blocks" % name)
		check_eq(Walls.is_face(d, c + DOWN), row[1], "%s casts a face" % name)
		check_eq(Walls.blocks(d, c + DOWN), row[5], "%s's face blocks" % name)
		check_eq(Walls.hardness(d, c) == Walls.UNBREAKABLE, row[6], "%s unbreakable for the pickaxe" % name)
		check_eq(Movement.is_blocked(d, c), row[4], "%s: Movement.is_blocked = Walls.blocks" % name)
	check(d.has_floor_piece(Vector2i(11, 2)) and not d.has_floor_piece(Vector2i(2, 2)) and Walls.kind_at(d, Vector2i(11, 2)) == 0,
		"a floor piece: the FLOOR_PIECE layer, nothing in the WALL byte (M7-rf)")
	# M7-rf: a stray retired kind 6 in the WALL byte is nothing (no wall, not built, no face, nothing to mine).
	put(d, Vector2i(17, 2), 6)
	var stray: StringName = Building.built_at(d, Vector2i(17, 2))[0]
	check(not Walls.is_wall(d, Vector2i(17, 2)) and not Walls.is_built(d, Vector2i(17, 2)) and not Walls.blocks(d, Vector2i(17, 2))
		and not Walls.is_face(d, Vector2i(17, 3)) and Walls.hardness(d, Vector2i(17, 2)) == 0
		and stray.is_empty(), "the retired kind 6 is no wall and nothing built")
	put(d, Vector2i(17, 2), Walls.KIND_NONE)
	# M7-rf: a wall standing on a floor piece: a wall in every way, the floor piece kept under it.
	put(d, Vector2i(20, 2), Walls.KIND_STONE)
	lay(d, Vector2i(20, 2))
	check(Walls.is_wall(d, Vector2i(20, 2)) and Walls.blocks(d, Vector2i(20, 2)) and Walls.blocks(d, Vector2i(20, 3))
		and Movement.is_blocked(d, Vector2i(20, 2)) and d.has_floor_piece(Vector2i(20, 2)), "a wall on a floor piece blocks as a wall")
	put(d, Vector2i(20, 2), Walls.KIND_NONE)
	lay(d, Vector2i(20, 2), false)
	check(Walls.is_door(d, Vector2i(5, 2)) and Walls.is_door(d, Vector2i(8, 2)) and Walls.is_open_door(d, Vector2i(8, 2))
		and not Walls.is_open_door(d, Vector2i(5, 2)), "doors: closed, open")
	check_eq(Walls.vertex(d, Vector2i(2, 2)), Walls.V_FLOOR, "the cave view's vertex ignores a built wall")
	check_eq(Walls.vertex(d, Vector2i(2, 3)), Walls.V_FLOOR, "and its face")
	check_eq(Walls.vertex(d, Vector2i(14, 2)), Walls.V_WALL, "a dungeon wall is a wall vertex")
	check_eq(Walls.vertex(d, Vector2i(14, 3)), Walls.V_FACE, "and its face")
	check_eq(Walls.wall_cells(d).size(), 4, "wall cells: stone, two doors, rock (no floor piece)")
	check_eq(Walls.max_hits(d, Vector2i(2, 2)), 0, "a built wall takes no hits")
	check(WorldData.placeable_blocks(WorldData.PLACEABLE_LANTERN) and WorldData.placeable_blocks(WorldData.PLACEABLE_TREE)
		and WorldData.placeable_blocks(WorldData.PLACEABLE_STUMP) == Config.TREE_STUMP_BLOCKS, "lantern, tree, stump block")


# --- recipes ---------------------------------------------------------------------------------------

func _check_recipes() -> void:
	for id: StringName in RECIPES:
		var want: Array = RECIPES[id]
		var r: Crafting.Recipe = Crafting.recipe(id)
		if not check(r != null, "%s has a recipe" % id):
			continue
		var want_station: String = want[0]
		check_eq(String(r.station), want_station, "%s station" % id)
		check_eq(r.out_count, want[1], "%s count" % id)
		var ins: Dictionary = want[2]
		check_eq(r.inputs.size(), ins.size(), "%s inputs" % id)
		for ing: Crafting.Ingredient in r.inputs:
			check_eq(ing.count, ins.get(ing.item, -1), "%s input %s" % [id, ing.item])
		check(r.classes.is_empty() and r.station != Crafting.ALCHEMY, "%s anyone's, not the alchemy table's" % id)
	check_eq(Crafting.index_of(&"potion_poison_fine"), 5, "the potions keep 0-5")
	check_eq(Crafting.index_of(&"torch"), 19, "the chain keeps 6-19")
	check_eq(Crafting.index_of(&"repair_sickle_t1"), 25, "the repairs keep 20-25")
	check_eq(Crafting.index_of(&"stone_wall"), 26, "the build pieces come after (26-30)")
	check_eq(Crafting.index_of(&"magic_circle"), 52, "then R89's (test_element); before them 52 recipes (M11b: the snare, the rare armour and its repair after the 31; M12a: the altar upgrade; R79: 14 of silver and tier 2; the hoe and the can; R81: the alchemy table)")
	# At a workbench with stones: the pieces; by hand: the workbench (logs), the axe (stones), the hoe and the watering can (both).
	var inv: Inventory = inv_with([[&"stone_a", 20], [&"planks", 10], [&"log", 4]])
	var shown: Array[StringName] = []
	for r2: Crafting.Recipe in Crafting.shown_recipes(Crafting.WORKBENCH, inv):
		shown.append(r2.id)
	for id2: StringName in [&"stone_wall", &"door", &"stone_floor", &"lantern"]:
		check(shown.has(id2), "the workbench shows %s" % id2)
	var hand: Array[StringName] = []
	for r3: Crafting.Recipe in Crafting.shown_recipes(Crafting.HAND, inv):
		hand.append(r3.id)
	check_eq(hand, [&"workbench", &"axe", &"hoe", &"watering_can"] as Array[StringName], "by hand: the workbench, the axe, the farm tools")
	var stones: Inventory = inv_with([[&"stone_a", 2]])
	check_eq(Crafting.shown_recipes(Crafting.HAND, stones).size(), 1, "stones only: the axe alone by hand")
	check(Crafting.craft(Crafting.recipe(&"axe"), "cleric", stones).ok() and stones.count_of(&"axe") == 1
		and stones.count_of(&"stone_a") == 0, "an axe from two stones, any class")
	# The three plain stones are one material: any two make the axe, and no recipe takes one of them without the others.
	var mixed: Inventory = inv_with([[&"stone_b", 1], [&"stone_c", 1]])
	check_eq(Crafting.shown_recipes(Crafting.HAND, mixed).size(), 1, "a pebble and a flat stone: the axe shows")
	check(Crafting.craft(Crafting.recipe(&"axe"), "archer", mixed).ok() and mixed.count_of(&"axe") == 1
		and mixed.count_of(&"stone_b") + mixed.count_of(&"stone_c") == 0, "and is made of them")
	for r4: Crafting.Recipe in Crafting.recipes():
		for ing2: Crafting.Ingredient in r4.inputs:
			var kinds: Array[StringName] = ing2.items()
			check(kinds.has(&"stone_a") == kinds.has(&"stone_b") and kinds.has(&"stone_a") == kinds.has(&"stone_c"), "%s takes all three stones or none" % r4.id)
	var mats: Inventory = inv_with([[&"stone_a", 7], [&"planks", 5]])
	for id3: StringName in [&"stone_wall", &"door", &"stone_floor", &"lantern"]:
		check(Crafting.craft(Crafting.recipe(id3), "miner", mats).ok(), "%s crafted" % id3)
	check_eq([mats.count_of(&"stone_wall"), mats.count_of(&"door"), mats.count_of(&"stone_floor"), mats.count_of(&"lantern"),
		mats.count_of(&"stone_a"), mats.count_of(&"planks")], [2, 1, 4, 1, 0, 0], "every input used, every output in")


# --- cost ---------------------------------------------------------------------------------------------

func _check_cost() -> void:
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var centre: Vector2 = d.altar_center_px()
	var radius: float = Config.SAFE_RADIUS_TILES * Config.TILE
	var inside: int = 0
	var bad: int = 0
	for y: int in range(d.altar_rect.position.y - 10, d.altar_rect.end.y + 10):
		for x: int in range(d.altar_rect.position.x - 10, d.altar_rect.end.x + 10):
			var p: Vector2 = Vector2(x * 16, y * 16)
			var lit: bool = true
			for corner: Vector2 in [p, p + Vector2(16, 0), p + Vector2(0, 16), p + Vector2(16, 16)]:
				lit = lit and corner.distance_to(centre) <= radius
			inside += 1 if lit else 0
			if Building.cost_at(d, Vector2i(x, y)) != (1 if lit else 2):
				bad += 1
	check_eq(bad, 0, "cost = 1 on every tile whose four corners are in the light, 2 elsewhere (23x23 tiles)")
	check_between(inside, 100, 200, "tiles in the light: %d" % inside)
	check_eq([Config.BUILD_COST_IN_LIGHT, Config.BUILD_COST_OUTSIDE_LIGHT], [1, 2], "the provisional costs")
	var carried: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	apply(carried, AltarMove.pickup_edits(carried))
	check_eq(Building.cost_at(carried, Vector2i(63, 50)), 2, "no altar (carried): the full cost")
	var dun: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	check_eq(Building.cost_at(dun, Aim.feet_cell(DungeonGen.arrival_point(dun))), 2, "the dungeon: the full cost")
	# The cost leaves the inventory: one piece in the light, two outside; the selected slot first.
	var w: WorldData = _seed_world()
	var feet: Vector2 = on(Vector2i(65, 52))
	var inv: Inventory = inv_with([[&"stone_wall", 3]])
	inv.add(&"stone_wall", 1)
	var o: WorldItems.Outcome = Building.build(w, feet, inv, 0, Vector2i(66, 51))
	check(o.ok() and o.count == 1 and inv.count_of(&"stone_wall") == 3, "in the light: one piece (%s)" % o.why)
	var feet2: Vector2 = on(Vector2i(72, 55))
	var inv2: Inventory = inv_with([[&"stone_wall", 1]])
	check_eq(Building.build(w, feet2, inv2, 0, Vector2i(72, 56)).why, Building.WHY_COST, "outside with one piece: refused")
	check_eq(inv2.count_of(&"stone_wall"), 1, "nothing taken")
	inv2.add(&"stone_wall", 2)
	var o2: WorldItems.Outcome = Building.build(w, feet2, inv2, 0, Vector2i(72, 56))
	check(o2.ok() and o2.count == 2 and inv2.count_of(&"stone_wall") == 1, "outside: two pieces (%s)" % o2.why)
	# One piece in the selected slot, the rest in another, something else in the last: the second piece is a wall too.
	var inv3: Inventory = Inventory.new()
	inv3.slots[0] = ItemStack.new(&"stone_wall", 1, ItemDB.Grade.NONE)
	inv3.slots[1] = ItemStack.new(&"stone_wall", 5, ItemDB.Grade.NONE)
	inv3.slots[inv3.size() - 1] = ItemStack.new(&"potion_healing", 3, ItemDB.Grade.COMMON)
	var o3: WorldItems.Outcome = Building.build(w, feet2, inv3, 0, Vector2i(72, 56))
	check(o3.ok() and inv3.stack_at(0) == null and inv3.count_of(&"stone_wall") == 4 and inv3.count_of(&"potion_healing") == 3,
		"two pieces from two stacks, the potions kept (%s; %s)" % [o3.why, inv3.describe()])


# --- placement rules ----------------------------------------------------------------------------------

func _check_rules() -> void:
	var d: WorldData = _plain()
	var feet: Vector2 = on(Vector2i(10, 10))
	# Reach and the map.
	check_eq(Building.refusal(d, feet, &"stone_wall", Vector2i(10, 8), 9), WorldItems.WHY_REACH, "two tiles away")
	check_eq(Building.refusal(d, feet, &"stone_wall", Vector2i(10, 10), 9), WorldItems.WHY_REACH, "the feet tile")
	check_eq(Building.refusal(d, feet, &"sword", Vector2i(11, 10), 9), Building.WHY_NOT_PIECE, "not a piece")
	check_eq(Building.refusal(d, on(Vector2i(0, 5)), &"stone_wall", Vector2i(-1, 5), 9), WorldItems.WHY_OUTSIDE, "outside the map")
	# Open ground: every piece, east of the feet (its face south-east, nobody there).
	for id: StringName in Building.PIECES:
		check_eq(Building.refusal(d, feet, id, Vector2i(11, 10), 9), "", "%s on open grass" % id)
	# A wall north of the placer: its face would cover the placer's feet.
	# playtest2 base-1: said as the placer's own feet under the wall's face (alone there: "someone stands there" misled; a step back moves
	# the aim with it, so the line says where to build from).
	check_eq(NamesKo.refusal(Building.refusal(d, feet, &"stone_wall", Vector2i(10, 9), 9)), "벽·문의 앞 칸에 서 있습니다 · 옆이나 뒤에서 지으세요",
		"a wall right north: its face on my feet")
	check_eq(Building.refusal(d, feet, &"stone_wall", Vector2i(10, 9), 9), Building.WHY_SELF_FACE, "the placer's own, not someone's")
	check_eq(Building.refusal(d, feet, Building.DOOR, Vector2i(10, 9), 9), Building.WHY_SELF_FACE,
		"a door right north too (review 12-12: the line says 벽·문)")
	check_eq(Building.refusal(d, feet, &"stone_wall", Vector2i(10, 9), 9, [on(Vector2i(10, 10))] as Array[Vector2]), WorldItems.WHY_BODY,
		"someone else there too: someone stands there")
	check_eq(Building.refusal(d, feet, &"stone_floor", Vector2i(10, 9), 9), "", "a floor there is fine")
	check_eq(Building.refusal(d, feet, &"lantern", Vector2i(10, 9), 9), "", "a lantern too (no face)")
	# Bodies: a player or a heretic on the tile or on the face tile.
	var bodies: Array[Vector2] = [on(Vector2i(11, 11))]
	check_eq(Building.refusal(d, feet, &"stone_wall", Vector2i(11, 10), 9, bodies), WorldItems.WHY_BODY, "a body on the face tile")
	check_eq(Building.refusal(d, feet, &"lantern", Vector2i(11, 11), 9, bodies), WorldItems.WHY_BODY, "a body on the tile")
	check_eq(Building.refusal(d, feet, &"stone_floor", Vector2i(11, 11), 9, bodies), "", "a floor under a body")
	check_eq(Building.refusal(d, feet, &"lantern", Vector2i(11, 10), 9, bodies), "", "a lantern beside the body")
	# Pieces, placeables, plants, fields, drops.
	lay(d, Vector2i(9, 11))
	# M7-rf (the human's decision: ● §3.1, §3.3 R37 "건설 벽은 바닥 위 별도 층"): a wall and a door stand on a floor piece.
	check_eq(Building.refusal(d, feet, &"stone_wall", Vector2i(9, 11), 9), "", "a wall on a floor piece (M7-rf; M7b: refused)")
	check_eq(Building.refusal(d, feet, &"door", Vector2i(9, 11), 9), "", "a door on a floor piece (M7-rf)")
	check_eq(Building.refusal(d, feet, &"stone_floor", Vector2i(9, 11), 9), Building.WHY_PIECE_THERE, "a floor on a floor piece")
	check_eq(Building.refusal(d, feet, &"lantern", Vector2i(9, 11), 9), "", "a lantern on a floor piece")
	var on_floor: WorldItems.Outcome = Building.build(d, feet, inv_with([[&"stone_wall", 4]]), 0, Vector2i(9, 11))
	check(on_floor.ok() and on_floor.edits.size() == 1 and on_floor.edits[0].layer == WorldData.Layer.WALL,
		"built on the floor piece: one WALL edit, the floor piece's layer untouched (%s)" % on_floor.why)
	# PROVISIONAL Config.BUILD_FLOOR_UNDER_WALL (off, README "M7-rf 벽 아래 바닥"): no floor piece under a built wall or door,
	# nor (M7-rf review) on the tile below it: its face, a door's doorway (open or closed), drawn over by the wall or door.
	check(not Config.BUILD_FLOOR_UNDER_WALL and not Building.floor_under_wall, "the provisional rule: lay the floor first")
	var under: WorldData = _plain()
	for k: int in [Walls.KIND_STONE, Walls.KIND_DOOR, Walls.KIND_DOOR_OPEN]:
		put(under, Vector2i(11, 9), k)
		check_eq(Building.refusal(under, feet, &"stone_floor", Vector2i(11, 9), 9), Building.WHY_FLOOR_FIRST,
			"a floor piece under a standing %s: lay the floor first" % Walls.KIND_NAMES[k])
		check_eq(Building.refusal(under, feet, &"stone_floor", Vector2i(11, 10), 9), Building.WHY_FLOOR_FIRST,
			"a floor piece on a standing %s's %s: lay the floor first (M7-rf review)" % [Walls.KIND_NAMES[k],
			"face tile" if k == Walls.KIND_STONE else "doorway"])
	put(under, Vector2i(11, 9), Walls.KIND_ROCK)
	check_eq(Building.refusal(under, feet, &"stone_floor", Vector2i(11, 10), 9), WorldItems.WHY_NOT_OPEN,
		"a dungeon wall's face: not open (as before, not 'lay the floor first')")
	put(under, Vector2i(11, 9), Walls.KIND_NONE)
	check_eq(Building.refusal(under, feet, &"stone_floor", Vector2i(11, 9), 9), "", "taken down: the floor goes there")
	check_eq(Building.refusal(under, feet, &"stone_floor", Vector2i(11, 10), 9), "", "and below it")
	var fo: WorldItems.Outcome = Building.build(under, feet, inv_with([[&"stone_floor", 4]]), 0, Vector2i(11, 9))
	check(fo.ok() and fo.edits.size() == 1 and fo.edits[0].layer == WorldData.Layer.FLOOR_PIECE
		and fo.edits[0].value == WorldData.FLOOR_PIECE_STONE and fo.edits[0].cell == Vector2i(11, 9) and fo.count == 2,
		"a floor piece is one FLOOR_PIECE edit (two pieces outside the light)")
	for p: int in [WorldData.PLACEABLE_TORCH, WorldData.PLACEABLE_TREE, WorldData.PLACEABLE_STUMP, WorldData.PLACEABLE_LANTERN,
			WorldData.PLACEABLE_WORKBENCH, WorldData.PLACEABLE_ENTRANCE, WorldData.PLACEABLE_ALTAR, WorldData.PLACEABLE_BAG]:
		d.set_value(WorldData.Layer.PLACEABLE, Vector2i(11, 9), p)
		for id2: StringName in Building.PIECES:
			check_eq(Building.refusal(d, feet, id2, Vector2i(11, 9), 9), WorldItems.WHY_NOT_OPEN,
				"%s on a %s" % [id2, WorldData.PLACEABLE_NAMES[p]])
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(11, 9), 0)
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(11, 9), WorldItems.value_of(&"stone_a"))
	check_eq(Building.refusal(d, feet, &"stone_floor", Vector2i(11, 9), 9), Building.WHY_GROWING, "a floor on a gatherable")
	check_eq(Building.refusal(d, feet, &"stone_wall", Vector2i(11, 8) + DOWN * 0, 9), WorldItems.WHY_REACH, "(reach)")
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(11, 9), 0)
	d.set_value(WorldData.Layer.FLOOR, Vector2i(11, 9), Terrain.SOIL)
	check_eq(Building.refusal(d, feet, &"lantern", Vector2i(11, 9), 9), Building.WHY_GROWING, "a lantern on tilled soil")
	d.set_value(WorldData.Layer.FLOOR, Vector2i(11, 9), Terrain.GRASS)
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(11, 9), Farming.Field.new(Farming.KIND_HEALING, 2, true).value())
	check_eq(Building.refusal(d, feet, &"stone_wall", Vector2i(11, 9), 9), Building.WHY_GROWING, "a wall on a crop")
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(11, 9), 0)
	d.drops[1] = WorldData.Drop.new(1, &"stone_a", 3, 0, Vector2i(11 * 16 + 8, 9 * 16 + 8))
	check_eq(Building.refusal(d, feet, &"stone_wall", Vector2i(11, 9), 9), WorldItems.WHY_NOT_OPEN, "a wall on a drop")
	check_eq(Building.refusal(d, feet, &"stone_floor", Vector2i(11, 9), 9), "", "a floor under a drop")
	d.drops.clear()
	# A wall's face may not cover anything: a drop, a gatherable, soil, a placeable below.
	var hides: Array[Array] = [[WorldData.Layer.VEGETATION, WorldItems.value_of(&"mushroom_a")], [WorldData.Layer.FLOOR, Terrain.SOIL],
		[WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_TORCH]]
	for h: Array in hides:
		var layer: int = h[0]
		var value: int = h[1]
		d.set_value(layer, Vector2i(11, 11), value)
		check_eq(Building.refusal(d, feet, &"stone_wall", Vector2i(11, 10), 9), Building.WHY_HIDES,
			"the face would cover a %s" % WorldData.LAYER_NAMES[layer])
		check_eq(Building.refusal(d, feet, &"stone_floor", Vector2i(11, 10), 9), "", "a floor has no face")
		d.set_value(layer, Vector2i(11, 11), 0 if layer != WorldData.Layer.FLOOR else Terrain.GRASS)
	d.drops[2] = WorldData.Drop.new(2, &"stone_a", 3, 0, Vector2i(11 * 16 + 8, 11 * 16 + 8))
	check_eq(Building.refusal(d, feet, &"door", Vector2i(11, 10), 9), Building.WHY_HIDES, "the face would cover a drop")
	d.drops.clear()
	# Doors: open ground below; nothing right below a door.
	put(d, Vector2i(11, 12), Walls.KIND_STONE)
	check_eq(Building.refusal(d, on(Vector2i(10, 11)), &"door", Vector2i(11, 11), 9), Building.WHY_DOOR_BELOW,
		"a door with a wall below")
	check_eq(Building.refusal(d, on(Vector2i(10, 11)), &"stone_wall", Vector2i(11, 11), 9), "",
		"a wall on that tile: fine (its face is the wall below's top)")
	put(d, Vector2i(11, 12), Walls.KIND_NONE)
	put(d, Vector2i(11, 10), Walls.KIND_DOOR)
	check_eq(Building.refusal(d, on(Vector2i(10, 11)), &"stone_wall", Vector2i(11, 11), 9), Building.WHY_DOOR_BELOW,
		"a wall right below a door")
	check_eq(Building.refusal(d, on(Vector2i(10, 11)), &"stone_floor", Vector2i(11, 11), 9), Building.WHY_FLOOR_FIRST,
		"a floor below a door, in its doorway: lay the floor first (M7-rf review; M7b allowed it)")
	check_eq(Building.refusal(d, on(Vector2i(10, 11)), &"lantern", Vector2i(11, 11), 9), WorldItems.WHY_NOT_OPEN,
		"no lantern in a doorway (a face tile)")
	put(d, Vector2i(11, 10), Walls.KIND_NONE)
	var bottom: WorldData = _plain(Vector2i(8, 6))
	check_eq(Building.refusal(bottom, on(Vector2i(3, 4)), &"door", Vector2i(3, 5), 9), Building.WHY_DOOR_BELOW,
		"a door on the bottom row (no tile below)")
	# A vertical run: a wall on the face tile of a built wall.
	put(d, Vector2i(14, 5), Walls.KIND_STONE)
	check(Walls.is_face(d, Vector2i(14, 6)), "the wall's face tile")
	check_eq(Building.refusal(d, on(Vector2i(13, 6)), &"stone_wall", Vector2i(14, 6), 9), "", "a wall on a built wall's face")
	put(d, Vector2i(14, 6), Walls.KIND_STONE)
	check(not Walls.is_face(d, Vector2i(14, 6)) and Walls.is_face(d, Vector2i(14, 7)), "the face moved down one tile")
	check_eq(Building.refusal(d, on(Vector2i(13, 7)), &"stone_floor", Vector2i(14, 7), 9), Building.WHY_FLOOR_FIRST,
		"a floor on the new face tile: lay the floor first (M7-rf review; M7b allowed it)")
	# Spots where players appear: the seed's spawn slots and the entrance's arrival point.
	var w: WorldData = _seed_world()
	var slot: Vector2 = w.altar_center_px() + Vector2(Config.SPAWN_SLOTS[4])  # (36, 52): tile (65, 50)
	var st: Vector2i = Aim.feet_cell(slot)
	check_eq(Building.refusal(w, on(st + Vector2i(1, -2)), &"stone_wall", st + UP, 9), WorldItems.WHY_RESERVED,
		"a wall whose face covers a spawn slot")
	check_eq(Building.refusal(w, on(st + Vector2i(1, 0)), &"lantern", st, 9), WorldItems.WHY_RESERVED, "a lantern on a spawn slot")
	check_eq(Building.refusal(w, on(st + Vector2i(1, 0)), &"stone_floor", st, 9), "", "a floor on a spawn slot")
	var arrive: Vector2i = Aim.feet_cell(DungeonGen.arrival_below(SurfaceGen.entrance_rect(w)))
	check_eq(Building.refusal(w, on(arrive + Vector2i(1, 1)), &"stone_wall", arrive, 9), WorldItems.WHY_RESERVED,
		"a wall on the entrance's arrival point")
	check_eq(Building.refusal(w, on(arrive + Vector2i(1, 1)), &"stone_wall", SurfaceGen.entrance_rect(w).position, 9),
		WorldItems.WHY_REACH, "(the entrance is out of reach from there)")
	var ent: Vector2i = SurfaceGen.entrance_rect(w).position
	check_eq(Building.refusal(w, on(ent + Vector2i(-1, 0)), &"stone_floor", ent, 9), WorldItems.WHY_NOT_OPEN, "not on the entrance")
	check_eq(Building.refusal(w, on(Vector2i(61, 47)), &"stone_floor", Vector2i(62, 47), 9), WorldItems.WHY_NOT_OPEN, "not on the altar")
	# build(): the slot checks.
	var inv: Inventory = inv_with([[&"stone_wall", 2], [&"sword", 1]])
	check_eq(Building.build(d, feet, inv, 9, Vector2i(11, 10)).why, WorldItems.WHY_BAD_SLOT, "a slot outside the hotbar")
	check_eq(Building.build(d, feet, inv, 2, Vector2i(11, 10)).why, WorldItems.WHY_EMPTY, "an empty slot")
	check_eq(Building.build(d, feet, inv, 1, Vector2i(11, 10)).why, Building.WHY_NOT_PIECE, "a sword")
	var o: WorldItems.Outcome = Building.build(d, feet, inv, 0, Vector2i(11, 10))
	check(o.ok() and o.edits.size() == 1 and o.edits[0].layer == WorldData.Layer.WALL
		and o.edits[0].value == Walls.pack(Walls.KIND_STONE, 0) and o.count == 2, "one WALL edit, two pieces outside the light")
	var lo: WorldItems.Outcome = Building.build(d, feet, inv_with([[&"lantern", 2]]), 0, Vector2i(9, 10))
	check(lo.ok() and lo.edits[0].layer == WorldData.Layer.PLACEABLE and lo.edits[0].value == WorldData.PLACEABLE_LANTERN,
		"the lantern is a PLACEABLE edit")


func _check_dungeon_rules() -> void:
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var arrival: Vector2 = DungeonGen.arrival_point(d)
	var f: Vector2i = Aim.feet_cell(arrival)
	var exit: Rect2i = DungeonGen.exit_rect(d)
	# The exit stairs (a blocking placeable on a face tile) and the rock above them.
	check_eq(Building.refusal(d, on(exit.position + DOWN), &"stone_floor", exit.position, 9), WorldItems.WHY_NOT_OPEN, "not on the stairs")
	check_eq(Building.refusal(d, on(exit.position + DOWN), &"stone_wall", exit.position + UP + UP, 9), WorldItems.WHY_REACH,
		"(the rock above the stairs is out of reach)")
	# A natural wall and its face tile.
	var rock: Vector2i = Walls.NO_CELL
	for c: Vector2i in Walls.wall_cells(d):
		if Walls.kind_at(d, c) == Walls.KIND_ROCK and Walls.is_face(d, c + DOWN) and not Movement.is_blocked(d, c + DOWN + DOWN) \
				and d.get_value(WorldData.Layer.PLACEABLE, c + DOWN) == 0 and d.get_value(WorldData.Layer.PLACEABLE, c) == 0:
			rock = c
			break
	if check(rock != Walls.NO_CELL, "a rock with a face and open floor below"):
		var stand: Vector2 = on(rock + DOWN + DOWN)
		check_eq(Building.refusal(d, stand, &"stone_wall", rock + DOWN, 9), WorldItems.WHY_NOT_OPEN, "not on a dungeon wall's face")
		check_eq(Building.refusal(d, stand, &"stone_floor", rock + DOWN, 9), WorldItems.WHY_NOT_OPEN, "no floor on it either")
		var placer: Vector2 = on(rock + DOWN + DOWN + Vector2i(0, 1))
		check_eq(Building.refusal(d, placer, &"stone_floor", rock + DOWN + DOWN, 9), "", "a floor on the dungeon floor")
	check_eq(Building.cost_at(d, f + Vector2i(1, 0)), 2, "the dungeon costs two")
	var inv: Inventory = inv_with([[&"stone_wall", 4]])
	var o: WorldItems.Outcome = Building.build(d, arrival, inv, 0, f + Vector2i(1, 1))
	check(o.ok() and inv.count_of(&"stone_wall") == 2, "a wall in the arrival room (%s)" % o.why)


# --- sealing ------------------------------------------------------------------------------------------

## The rectangle ring x0..x1 / y0..y1 (perimeter tiles), as built walls, except the tiles in `gaps` and the tiles that hold a
## placeable (kept: they block anyway). A gap in a north or south side is a way out; in a west or east side a single gap
## is the face tile of the wall above it (blocked, like a dungeon wall's: a sideways way needs two tiles).
static func ring(d: WorldData, x0: int, y0: int, x1: int, y1: int, gaps: Array[Vector2i]) -> void:
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var c: Vector2i = Vector2i(x, y)
			if (x == x0 or x == x1 or y == y0 or y == y1) and not gaps.has(c) \
					and d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE:
				d.set_value(WorldData.Layer.VEGETATION, c, 0)
				put(d, c, Walls.KIND_STONE)


func _check_sealing() -> void:
	check_eq(Config.BUILD_SEAL_REACH_TILES, 12, "the provisional reach")
	# A ring around the altar (every spawn slot within 12 of every inside tile), one gap on the west side.
	var d: WorldData = _seed_world()
	var gap: Vector2i = Vector2i(56, 49)
	ring(d, 56, 39, 70, 57, [gap + UP, gap])
	var spots: Array[Vector2] = WorldItems.reserved_feet(d)
	for s: Vector2 in spots.slice(1):
		check(Building.reaches(d, Aim.feet_cell(s), {} as Dictionary[Vector2i, bool]), "slot %s walks out through the gap" % s)
	check(Movement.is_blocked(d, gap + UP) and not Movement.is_blocked(d, gap), "a two-tile gap on the west side: one way out")
	var feet: Vector2 = on(gap + Vector2i(-1, 1))
	check_eq(Building.refusal(d, feet, &"stone_wall", gap, 9), Building.WHY_SEALS, "the wall closing the ring: refused")
	check_eq(Building.refusal(d, feet, &"lantern", gap, 9), Building.WHY_SEALS, "a lantern closing it: refused")
	check_eq(Building.refusal(d, feet, &"stone_floor", gap, 9), "", "a floor (nothing blocks)")
	check_eq(Building.refusal(d, feet, &"door", gap, 9), Building.WHY_DOOR_BELOW, "(a door there: a wall below it)")
	# The gap on the north side, where a door has open ground below: the door is allowed (anyone opens it).
	var d2: WorldData = _seed_world()
	var gap2: Vector2i = Vector2i(63, 39)
	ring(d2, 56, 39, 70, 57, [gap2])
	for c: Vector2i in [gap2 + DOWN]:
		d2.set_value(WorldData.Layer.VEGETATION, c, 0)
	var feet2: Vector2 = on(gap2 + Vector2i(-1, -1))
	check_eq(Building.refusal(d2, feet2, &"stone_wall", gap2, 9), Building.WHY_SEALS, "a wall closing the north gap: refused")
	check_eq(Building.refusal(d2, feet2, &"door", gap2, 9), "", "a door there: allowed (doors count as open)")
	put(d2, gap2, Walls.KIND_DOOR)
	for s2: Vector2 in WorldItems.reserved_feet(d2).slice(1):
		check(Building.reaches(d2, Aim.feet_cell(s2), {} as Dictionary[Vector2i, bool]), "slot %s walks out through the door" % s2)
	# A bigger ring (13 tiles from the slots): no slot is walled in, so the last wall is allowed.
	var d3: WorldData = _seed_world()
	var gap3: Vector2i = Vector2i(50, 48)
	ring(d3, 50, 34, 77, 62, [gap3])
	check_eq(Building.refusal(d3, on(gap3 + Vector2i(-1, -1)), &"stone_wall", gap3, 9), "", "a big ring may close")
	# The entrance's arrival point: walls around it; the last one refused.
	var d4: WorldData = _seed_world()
	var arrive: Vector2i = Aim.feet_cell(DungeonGen.arrival_below(SurfaceGen.entrance_rect(d4)))
	var g4: Vector2i = arrive + Vector2i(0, 3)
	ring(d4, arrive.x - 3, arrive.y - 2, arrive.x + 3, arrive.y + 3, [g4])
	check(Building.reaches(d4, arrive, {} as Dictionary[Vector2i, bool]), "the arrival point walks out through the south gap")
	check_eq(Building.refusal(d4, on(g4 + Vector2i(1, 1)), &"stone_wall", g4, 9), Building.WHY_SEALS, "the arrival point walled in")
	# A station closing a ring (WorldItems.place uses the same rule).
	var d5: WorldData = _seed_world()
	var g5: Array[Vector2i] = [Vector2i(62, 57), Vector2i(63, 57), Vector2i(64, 57)]
	ring(d5, 56, 39, 70, 57, g5)
	for c5: Vector2i in g5:
		d5.set_value(WorldData.Layer.VEGETATION, c5, 0)
	var o5: WorldItems.Outcome = WorldItems.place(d5, on(Vector2i(63, 58)), inv_with([[&"workbench", 1]]), 0, Vector2i(63, 57))
	check_eq(o5.why, Building.WHY_SEALS, "a workbench closing the ring: refused")
	# The altar put down inside a closed ring: its spawn slots walled in.
	var d6: WorldData = _seed_world()
	ring(d6, 20, 20, 32, 32, [] as Array[Vector2i])
	apply(d6, AltarMove.pickup_edits(d6))
	var rect: Rect2i = Rect2i(25, 25, 3, 3)
	check_eq(AltarMove.place_refusal(d6, rect), AltarMove.WHY_WALLED_IN, "the altar in a closed ring: refused")
	ring(d6, 20, 20, 32, 32, [] as Array[Vector2i])
	put(d6, Vector2i(26, 20), Walls.KIND_DOOR)
	check_eq(AltarMove.place_refusal(d6, rect), "", "with a door in the ring: allowed")
	# reaches(): blocked start, extra cells.
	var p: WorldData = _plain(Vector2i(40, 40))
	check(Building.reaches(p, Vector2i(20, 20), {} as Dictionary[Vector2i, bool]), "open ground reaches")
	put(p, Vector2i(20, 20), Walls.KIND_STONE)
	check(not Building.reaches(p, Vector2i(20, 20), {} as Dictionary[Vector2i, bool]), "a blocked start reaches nothing")
	var box: Dictionary[Vector2i, bool] = {}
	for i: int in range(-2, 3):
		for c6: Vector2i in [Vector2i(5 + i, 3), Vector2i(5 + i, 7), Vector2i(3, 5 + i), Vector2i(7, 5 + i)]:
			box[c6] = true
	check(not Building.reaches(p, Vector2i(5, 5), box), "extra blocked cells around it: walled in")
	_check_sealing_others()
	_check_seals_same_answer()
	_check_seal_cost()


## M7-fix (PROVISIONAL README "M7-fix 다른 사람 가두기"): the other players' feet walk like the spots where players appear:
## a ring around someone else may not close without a door (Building.refusal's `others`, WorldItems.place's too).
func _check_sealing_others() -> void:
	var d: WorldData = _plain(Vector2i(40, 40))
	var b: Vector2 = on(Vector2i(20, 21))
	var gap: Vector2i = Vector2i(20, 17)
	ring(d, 17, 17, 23, 23, [gap])
	var me: Vector2 = on(gap + Vector2i(-1, -1))
	var others: Array[Vector2] = [b]
	check(Building.reaches(d, Aim.feet_cell(b), {} as Dictionary[Vector2i, bool]), "the other player walks out of the north gap")
	check_eq(Building.refusal(d, me, &"stone_wall", gap, 9, others, [] as Array[Vector2], others), Building.WHY_SEALS,
		"the wall closing a ring round another player: refused (it would wall them in)")
	check_eq(Building.refusal(d, me, &"stone_wall", gap, 9), "", "with nobody inside it closes (M7b)")
	check_eq(Building.refusal(d, me, &"door", gap, 9, others, [] as Array[Vector2], others), "", "a door there: allowed")
	var d2: WorldData = _plain(Vector2i(40, 40))
	ring(d2, 17, 17, 23, 23, [Vector2i(19, 17), Vector2i(20, 17), Vector2i(21, 17)])
	var o2: WorldItems.Outcome = WorldItems.place(d2, on(Vector2i(20, 16)), inv_with([[&"workbench", 1]]), 0, Vector2i(20, 17),
		others, [] as Array[Vector2], others)
	check_eq(o2.why, Building.WHY_SEALS, "a workbench closing a ring round another player: refused")
	var o4: WorldItems.Outcome = WorldItems.place(d2, on(Vector2i(20, 18)), inv_with([[&"workbench", 1]]), 0, Vector2i(20, 17))
	check_eq(o4.why, Building.WHY_SEALS, "a workbench closing the ring round its own placer: refused (nothing takes it away again)")
	var o3: WorldItems.Outcome = WorldItems.place(d2, on(Vector2i(20, 16)), inv_with([[&"workbench", 1]]), 0, Vector2i(20, 17))
	check(o3.ok(), "with nobody inside: put down (%s)" % o3.why)
	# Against the map's top edge: no feet fit on the top row, so it is no way out.
	var d3: WorldData = _plain(Vector2i(40, 40))
	ring(d3, 17, 1, 23, 7, [Vector2i(20, 7), Vector2i(18, 1), Vector2i(19, 1), Vector2i(20, 1), Vector2i(21, 1), Vector2i(22, 1)])
	var in_there: Array[Vector2] = [on(Vector2i(20, 4))]
	check_eq(Building.refusal(d3, on(Vector2i(21, 8)), &"stone_wall", Vector2i(20, 7), 9, in_there, [] as Array[Vector2], in_there), Building.WHY_SEALS,
		"a ring open only to the top row: closed")


## M7b's breadth-first sealing walk, written out (the reference the M7-fix walk must agree with).
static func _ref_pass(data: WorldData, c: Vector2i, extra: Dictionary[Vector2i, bool]) -> bool:
	if not data.in_bounds(c) or extra.has(c) or c.y == 0:
		return false
	if Walls.is_door(data, c) or (not Walls.is_wall(data, c) and Walls.is_door(data, c + UP)):
		return true
	return not Movement.is_blocked(data, c)


static func _ref_reaches(data: WorldData, start: Vector2i, extra: Dictionary[Vector2i, bool]) -> bool:
	var r: int = Config.BUILD_SEAL_REACH_TILES
	if not _ref_pass(data, start, extra):
		return false
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var queue: Array[Vector2i] = [start]
	var i: int = 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		for st: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = c + st
			if seen.has(n) or not _ref_pass(data, n, extra):
				continue
			if maxi(absi(n.x - start.x), absi(n.y - start.y)) >= r:
				return true
			seen[n] = true
			queue.append(n)
	return false


static func _ref_seals(data: WorldData, cells: Array[Vector2i], spots: Array[Vector2]) -> bool:
	var extra: Dictionary[Vector2i, bool] = {}
	for c: Vector2i in cells:
		extra[c] = true
	var none: Dictionary[Vector2i, bool] = {}
	var r: int = Config.BUILD_SEAL_REACH_TILES
	for s: Vector2 in spots:
		var start: Vector2i = Aim.feet_cell(s)
		var near: bool = false
		for c2: Vector2i in cells:
			if maxi(absi(c2.x - start.x), absi(c2.y - start.y)) <= r + 1:
				near = true
		if near and not _ref_reaches(data, start, extra) and _ref_reaches(data, start, none):
			return true
	return false


## M7-fix: the cheaper sealing walk (Building.seals: the ring detour, deepest first, the shut-in region shared) gives M7b's
## answer: random walls, doors and gaps on a 30x30 map, random spots, every wall / lantern / 3x1 station tried on random
## open tiles; reaches() alike from random starts.
func _check_seals_same_answer() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var same: int = 0
	var differ: int = 0
	var sealed: int = 0
	var fast: int = 0
	for layout: int in 6:
		rng.seed = 7700 + layout
		var d: WorldData = _plain(Vector2i(30, 30))
		var density: float = 0.12 + 0.05 * layout
		for i: int in roundi(900 * density):
			var c: Vector2i = Vector2i(rng.randi_range(0, 29), rng.randi_range(0, 29))
			put(d, c, Walls.KIND_DOOR if rng.randf() < 0.1 else Walls.KIND_STONE)
		if layout % 2 == 1:
			ring(d, 6, 6, 22, 20, [Vector2i(14, 6)])
		var spots: Array[Vector2] = []
		while spots.size() < 6:
			var sc: Vector2i = Vector2i(rng.randi_range(1, 28), rng.randi_range(1, 28))
			if not Movement.is_blocked(d, sc):
				spots.append(on(sc))
		for t: int in 120:
			var c2: Vector2i = Vector2i(rng.randi_range(0, 29), rng.randi_range(0, 29))
			var cells: Array[Vector2i] = []
			match t % 3:
				0:
					cells = Building.blocked_cells(d, Building.STONE_WALL, c2)
				1:
					cells = [c2]
				2:
					cells = [c2, c2 + Vector2i(1, 0), c2 + Vector2i(2, 0)]
			var want: bool = _ref_seals(d, cells, spots)
			var got: bool = Building.seals(d, cells, spots)
			if want == got:
				same += 1
			else:
				differ += 1
				if differ <= 3:
					check(false, "layout %d, cells %s: seals %s, M7b's walk %s" % [layout, cells, got, want])
			sealed += 1 if want else 0
			fast += 1 if Building.detours(d, cells) else 0
			var start: Vector2i = Vector2i(rng.randi_range(0, 29), rng.randi_range(0, 29))
			var ex: Dictionary[Vector2i, bool] = {}
			for c3: Vector2i in cells:
				ex[c3] = true
			if Building.reaches(d, start, ex) != _ref_reaches(d, start, ex):
				differ += 1
				if differ <= 3:
					check(false, "layout %d: reaches from %s differs" % [layout, start])
	check(differ == 0 and same == 720, "the walk agrees with M7b's on %d of 720 tries (%d seal, %d take the detour)" % [
		same, sealed, fast])
	# A dead-end corridor whose last tile is exactly the reach from the spot: blocking that tile walls the spot in, though
	# the ring round it is one run (seals walks it: no open ring tile is that far). Trees block without faces.
	var cor: WorldData = _plain(Vector2i(30, 12))
	for y: int in 12:
		for x: int in 30:
			if not (y == 5 and x >= 5 and x <= 5 + Config.BUILD_SEAL_REACH_TILES):
				cor.set_value(WorldData.Layer.PLACEABLE, Vector2i(x, y), WorldData.PLACEABLE_TREE)
	var end: Vector2i = Vector2i(5 + Config.BUILD_SEAL_REACH_TILES, 5)
	var at_start: Array[Vector2] = [on(Vector2i(5, 5))]
	check(Building.detours(cor, [end] as Array[Vector2i]), "the corridor's end: one run round it")
	check(_ref_seals(cor, [end] as Array[Vector2i], at_start) and Building.seals(cor, [end] as Array[Vector2i], at_start),
		"blocking a corridor's end exactly the reach away walls its spot in (M7b's walk and seals agree)")
	var short: Array[Vector2i] = [end + Vector2i(-1, 0)]
	check(Building.seals(cor, short, at_start) and _ref_seals(cor, short, at_start), "one short of it too (two runs: walked)")
	check(sealed >= 10 and fast >= 100, "the tries cover both answers and the detour (%d sealed, %d detour)" % [sealed, fast])


## M7-fix (README "M7-fix 봉쇄 검사 비용"): what the seal check costs near the altar's nine spawn slots on seed 1, where M7b
## paid about 16 ms a call (the build ghost and every build request): every tile of the 23x23 box round the altar, open
## ground and with a ring of walls round the light that has one gap. Mean and worst are noted; the guard is the mean.
func _check_seal_cost() -> void:
	var results: PackedStringArray = []
	var worst_mean: float = 0.0
	for layout: int in 2:
		var d: WorldData = _seed_world()
		if layout == 1:
			ring(d, 56, 39, 70, 57, [Vector2i(56, 48), Vector2i(56, 49)])
		var spots: Array[Vector2] = WorldItems.reserved_feet(d)
		var centre: Vector2i = Aim.cell_of(d.altar_center_px())
		var n: int = 0
		var total: int = 0
		var worst: int = 0
		for y: int in range(centre.y - 11, centre.y + 12):
			for x: int in range(centre.x - 11, centre.x + 12):
				var c: Vector2i = Vector2i(x, y)
				if Movement.is_blocked(d, c):
					continue
				var cells: Array[Vector2i] = Building.blocked_cells(d, Building.STONE_WALL, c)
				var t0: int = Time.get_ticks_usec()
				Building.seals(d, cells, spots)
				var dt: int = Time.get_ticks_usec() - t0
				total += dt
				worst = maxi(worst, dt)
				n += 1
		var mean: float = float(total) / maxf(1.0, float(n)) / 1000.0
		worst_mean = maxf(worst_mean, mean)
		results.append("%s: %d tiles, mean %.3f ms, worst %.2f ms" % ["open" if layout == 0 else "ring", n, mean, worst / 1000.0])
	note("seal check near the spawn slots (seed 1): %s (M7b: about 16 ms a call)" % "; ".join(results))
	check(worst_mean < 2.0, "the seal check near the spawn slots averages under 2 ms a call (%.3f ms)" % worst_mean)


# --- collision -----------------------------------------------------------------------------------------

static func walk(d: WorldData, from: Vector2, dir: Vector2i, ticks: int) -> Vector2:
	var p: Vector2 = from
	for i: int in ticks:
		p = Movement.step(d, p, dir, TICK)
	return p


func _check_collision() -> void:
	var d: WorldData = _plain()
	put(d, Vector2i(10, 10), Walls.KIND_STONE)
	put(d, Vector2i(12, 10), Walls.KIND_DOOR)
	lay(d, Vector2i(14, 10))
	put(d, Vector2i(16, 10), Walls.KIND_STONE)  # M7-rf: a wall standing on a floor piece
	lay(d, Vector2i(16, 10))
	lay(d, Vector2i(16, 11))
	var from_s: Vector2 = Vector2(10.5 * 16, 15 * 16)
	check_eq(walk(d, Vector2(16.5 * 16, 15 * 16), Vector2i(0, -1), 180).y, 12 * 16 + Config.FEET_HEIGHT,
		"a wall on a floor piece (and its face over another): stops at its face's bottom, like any wall (M7-rf)")
	check_eq(walk(d, from_s, Vector2i(0, -1), 180).y, 12 * 16 + Config.FEET_HEIGHT, "north into a wall: stops at its face's bottom")
	check_eq(walk(d, Vector2(10.5 * 16, 6 * 16), Vector2i(0, 1), 180).y, 10 * 16.0, "south into a wall: stops at its top")
	check_eq(walk(d, Vector2(12.5 * 16, 15 * 16), Vector2i(0, -1), 180).y, 12 * 16 + Config.FEET_HEIGHT, "a closed door stops it")
	put(d, Vector2i(12, 10), Walls.KIND_DOOR_OPEN)
	check(walk(d, Vector2(12.5 * 16, 15 * 16), Vector2i(0, -1), 180).y < 9 * 16, "an open door lets it through (and its face)")
	check(walk(d, Vector2(14.5 * 16, 15 * 16), Vector2i(0, -1), 180).y < 9 * 16, "a floor piece is walked over")
	var side: Vector2 = walk(d, Vector2(8 * 16, 10.5 * 16), Vector2i(1, 0), 120)
	check_eq(side.x, 10 * 16 - Config.FEET_HALF_WIDTH, "east into the wall's side: flush")
	var row: WorldData = _plain()
	for x: int in range(3, 19):
		put(row, Vector2i(x, 10), Walls.KIND_STONE)
	var slide: Vector2 = walk(row, Vector2(5 * 16, 13 * 16), Vector2i(1, -1), 60)
	check(slide.x > 5 * 16 + 40 and is_equal_approx(slide.y, 12 * 16 + Config.FEET_HEIGHT),
		"a diagonal slides east along a wall's face (%s)" % slide)
	check(Movement.can_stand(d, walk(d, from_s, Vector2i(-1, -1), 300)), "never inside a wall")


static func _due(queue: Array[Array]) -> int:
	var t: int = queue[0][0]
	return t


## The dungeon test's prediction walk among built walls and doors: the client's prediction never needs a correction.
func _check_prediction() -> void:
	var d: WorldData = _plain(Vector2i(30, 24))
	for x: int in range(6, 20):
		put(d, Vector2i(x, 6), Walls.KIND_STONE)
		put(d, Vector2i(x, 16), Walls.KIND_STONE)
	for y: int in range(6, 17):
		put(d, Vector2i(6, y), Walls.KIND_STONE)
		put(d, Vector2i(19, y), Walls.KIND_STONE)
	put(d, Vector2i(12, 16), Walls.KIND_DOOR_OPEN)
	put(d, Vector2i(15, 16), Walls.KIND_DOOR)
	put(d, Vector2i(10, 10), Walls.KIND_STONE)
	# M7-rf: the whole room, its walls and doors included, stands on floor pieces (they never block: the same walk as M7b's).
	for fy: int in range(6, 18):
		for fx: int in range(6, 20):
			lay(d, Vector2i(fx, fy))
	var start: Vector2 = on(Vector2i(12, 12))
	var host: PlayerSim = PlayerSim.new()
	host.pos = start
	var client: Prediction = Prediction.new()
	client.setup(d, start, RigData.Dir.SOUTH, 0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var queue: Array[Array] = []
	var dir: Vector2i = Vector2i.ZERO
	var blocked: int = 0
	var outside: int = 0
	for t: int in 1500:
		if t % 30 == 0:
			dir = Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
		var sent: NetProtocol.InputFrame = client.step_frame(NetProtocol.InputFrame.new(0, dir))
		if sent != null:
			var before: Vector2 = host.pos
			host.step(d, sent.dir, sent.look, -1, Vector2i.ZERO, Config.NET_TICK)
			if dir != Vector2i.ZERO and host.pos.distance_to(before) < 1.0:
				blocked += 1
			if host.pos.y > 17 * 16:
				outside += 1
			var st: NetProtocol.PlayerState = NetProtocol.PlayerState.new()
			st.pos = host.pos
			st.facing = host.facing
			st.walking = host.walking
			st.ack = sent.seq
			st.map = Config.MAP_SURFACE
			queue.append([t + 6, st])
		while not queue.is_empty() and _due(queue) <= t:
			var item: Array = queue.pop_front()
			var state: NetProtocol.PlayerState = item[1]
			client.reconcile(state)
	check(blocked > 50, "the walk ran into built walls and the closed door (%d blocked steps)" % blocked)
	check_eq(client.max_error_px, 0.0, "prediction = host among built walls and doors (never corrected)")
	check(Movement.can_stand(d, host.pos), "never inside a wall")
	note("prediction walk: %d blocked steps, %d ticks south of the room (out through the open door)" % [blocked, outside])


# --- heretics and shots -------------------------------------------------------------------------------

func _check_heretics_and_shots() -> void:
	var d: WorldData = _plain(Vector2i(30, 24))
	for x: int in range(8, 17):
		put(d, Vector2i(x, 8), Walls.KIND_STONE)
		put(d, Vector2i(x, 14), Walls.KIND_STONE)
	for y: int in range(8, 15):
		put(d, Vector2i(8, y), Walls.KIND_STONE)
		put(d, Vector2i(16, y), Walls.KIND_STONE)
	put(d, Vector2i(12, 14), Walls.KIND_DOOR)
	var inside: Vector2 = on(Vector2i(12, 11))
	var out_south: Vector2 = on(Vector2i(12, 18))
	check(not Combat.line_clear(d, Combat.body_point(out_south), Combat.body_point(inside)), "a closed door hides the room")
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	var p: Player = Player.new()
	p.setup(d, "paladin", inside)
	_nodes.append(p)
	var h: HereticSim = a.spawn_heretic(out_south)
	var players: Array[Player] = [p]
	var never_inside: bool = true
	for t: int in 600:
		a.step(players)
		var c: Vector2i = Aim.feet_cell(h.pos)
		if c.y < 15 and c.y > 8 and c.x > 8 and c.x < 16:
			never_inside = false
	check(never_inside and not a.can_target(h, p), "the heretic never gets in nor targets the player behind walls")
	check_eq(p.vitals.hp, Config.PLAYER_HP_MAX, "the player behind the closed door is unhurt")
	put(d, Vector2i(12, 14), Walls.KIND_DOOR_OPEN)
	check(Combat.line_clear(d, Combat.body_point(out_south), Combat.body_point(on(Vector2i(12, 12)))), "through the open door: in sight")
	# A shot stops at a built wall (the arrow's grid walk, Combat.blocks_line).
	check(Combat.blocks_line(d, Vector2i(8, 10)) and Combat.blocks_line(d, Vector2i(9, 9)), "walls and faces stop shots")
	check(not Combat.blocks_line(d, Vector2i(12, 14)) and not Combat.blocks_line(d, Vector2i(12, 15)), "an open doorway does not")
	_check_spawn_tiles()


## M7-fix: the spawn tiles are the map's own terrain (Arena.terrain_blocked) and never follow building; the live world is
## checked when a heretic is put down (Arena.spawn_ok: no built wall under it, in no doorway). M7b walked the dungeon from its
## arrival through closed doors and noticed building by counts: a legal door-and-walls ring around the arrival room, its door
## shut, left the dungeon without a spawn tile (443 -> 0 on seed 1).
func _check_spawn_tiles() -> void:
	var w: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var arena: Arena = Arena.new()
	arena.setup(w, 1)
	var cells0: Array[Vector2i] = arena.spawn_cells.duplicate()
	var spawn: Vector2i = arena.spawn_cells[arena.spawn_cells.size() / 2]
	check(arena.spawn_ok(Arena.spawn_feet(spawn), []), "a spawn tile: a heretic may appear there")
	put(w, spawn, Walls.KIND_STONE)
	check(not arena.sync_world() and arena.spawn_cells == cells0, "a wall on a spawn tile: the spawn tiles stay (terrain)")
	check_eq(Arena.surface_spawn_cells(w, SafeZone.for_world(w)), cells0, "worked out from scratch with the wall: the same")
	check(not arena.spawn_ok(Arena.spawn_feet(spawn), []), "but no heretic appears in the wall (spawn_ok: the live world)")
	check(not arena.spawn_ok(Arena.spawn_feet(spawn + DOWN), []), "nor on its face")
	put(w, spawn, Walls.KIND_DOOR_OPEN)
	check(not arena.spawn_ok(Arena.spawn_feet(spawn), []) and not arena.spawn_ok(Arena.spawn_feet(spawn + DOWN), []),
		"an open door: none in its doorway (it could not close on one)")
	put(w, spawn, Walls.KIND_STONE)
	lay(w, spawn)
	check(not arena.sync_world() and arena.spawn_cells == cells0 and not arena.spawn_ok(Arena.spawn_feet(spawn), []),
		"a wall standing on a floor piece: the spawn tiles stay (terrain), none in the wall (M7-rf)")
	put(w, spawn, Walls.KIND_NONE)
	check(arena.spawn_ok(Arena.spawn_feet(spawn), []), "a floor piece: open ground")
	check(not arena.sync_world() and arena.spawn_cells == cells0, "and the spawn tiles stay (terrain only, M7-rf's layer too)")
	check_eq(Arena.surface_spawn_cells(w, SafeZone.for_world(w)), cells0, "worked out from scratch with the floor piece: the same")
	lay(w, spawn, false)
	check(arena.spawn_ok(Arena.spawn_feet(spawn), []) and arena.spawn_cells == cells0, "taken down: as before")
	check_eq(Arena.surface_spawn_cells(w, SafeZone.for_world(w)), cells0, "worked out from scratch: the same tiles")
	# Ash behind walls: in a shut ring nobody could leave it, and he kept a place of the cap.
	var no: Array[Player] = []
	var tiles: Array[Dictionary] = []
	check(arena._leads_away(spawn, no, tiles), "a spawn tile in the open: a way leads off")
	for x: int in range(-3, 4):
		for y: int in range(-3, 4):
			if maxi(absi(x), absi(y)) == 3:
				put(w, spawn + Vector2i(x, y), Walls.KIND_DOOR if x == 0 and y == 3 else Walls.KIND_STONE)
	check(arena.spawn_ok(Arena.spawn_feet(spawn), []) and not arena._leads_away(spawn, no, tiles), "walled in with a shut door: no heretic there")
	put(w, spawn + Vector2i(0, 3), Walls.KIND_DOOR_OPEN)
	check(arena._leads_away(spawn, no, tiles), "its door open: again")
	# The dungeon: walls and a door around the arrival room (Chebyshev 3), the door shut.
	var dun: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var dun_arena: Arena = Arena.new()
	dun_arena.setup(dun, 1)
	var before: Array[Vector2i] = dun_arena.spawn_cells.duplicate()
	var f: Vector2i = Aim.feet_cell(DungeonGen.arrival_point(dun))
	var ring_cells: Array[Vector2i] = []
	for x: int in range(f.x - 3, f.x + 4):
		for y: int in range(f.y - 3, f.y + 4):
			var c: Vector2i = Vector2i(x, y)
			if maxi(absi(x - f.x), absi(y - f.y)) == 3 and dun.in_bounds(c) and not Walls.is_wall(dun, c) \
					and not Walls.is_face(dun, c):
				ring_cells.append(c)
	var door_at: Vector2i = Walls.NO_CELL
	for c2: Vector2i in ring_cells:
		if c2.y == f.y + 3 and door_at == Walls.NO_CELL and not Walls.is_wall(dun, c2 + DOWN):
			door_at = c2
	for c3: Vector2i in ring_cells:
		put(dun, c3, Walls.KIND_DOOR if c3 == door_at else Walls.KIND_STONE)
	check(door_at != Walls.NO_CELL, "a ring of %d walls and a door at %s round the arrival room" % [ring_cells.size(), door_at])
	dun_arena.sync_world()
	check_eq(dun_arena.spawn_cells, before, "the door shut: the dungeon's spawn tiles are as before (%d)" % before.size())
	check_eq(Arena.dungeon_spawn_cells(dun), before, "worked out from scratch: the same (the terrain only)")
	check(dun_arena.spawns_now(), "and it spawns")
	var deep: Player = Player.new()
	deep.setup(dun, "paladin", DungeonGen.arrival_point(dun), Config.SPAWN_FACING)
	_nodes.append(deep)
	var spawned: int = 0
	for i: int in 30:
		if dun_arena.try_spawn([deep] as Array[Player]) != null:
			spawned += 1
	check(spawned > 0, "heretics still appear in the dungeon with the arrival room shut (%d of 30 tries)" % spawned)
	var on_built: int = 0
	for h: HereticSim in dun_arena.heretics:
		for cell: Vector2i in Arena.cells_under(Movement.feet_box(h.pos)):
			if Walls.kind_at(dun, cell) != Walls.KIND_NONE or Building.door_cell(dun, cell) != Walls.NO_CELL:
				on_built += 1
	check_eq(on_built, 0, "none on a built tile or in the doorway")


# --- taking down -------------------------------------------------------------------------------------

## M7-rf (the human's decision): a wall, a door (closed or open) or a lantern standing on a floor piece comes down first, with
## its own piece back, and the floor piece stays (its layer untouched); a later right-click takes the floor piece up (a
## stone floor back); then nothing is built there. A full inventory: each piece at the feet as a drop.
func _check_demolish_top_first() -> void:
	var d: WorldData = _plain()
	var feet: Vector2 = on(Vector2i(10, 10))
	for c: Vector2i in [Vector2i(11, 9), Vector2i(9, 9), Vector2i(11, 11), Vector2i(9, 11)]:
		lay(d, c)
	put(d, Vector2i(11, 9), Walls.KIND_STONE)
	put(d, Vector2i(9, 9), Walls.KIND_DOOR)
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(11, 11), WorldData.PLACEABLE_LANTERN)
	put(d, Vector2i(9, 11), Walls.KIND_DOOR)
	var opened: WorldItems.Outcome = Building.toggle_door(d, feet, Vector2i(9, 11))
	apply(d, opened.edits)
	check(opened.ok() and Walls.is_open_door(d, Vector2i(9, 11)) and d.has_floor_piece(Vector2i(9, 11)),
		"a door on a floor piece opens: the floor piece stays under it")
	var inv: Inventory = Inventory.new()
	var hash0: String = d.content_hash()
	# [aimed tile, the top piece, its layer]
	for row: Array in [[Vector2i(11, 9), &"stone_wall", WorldData.Layer.WALL], [Vector2i(9, 9), &"door", WorldData.Layer.WALL],
			[Vector2i(11, 11), &"lantern", WorldData.Layer.PLACEABLE], [Vector2i(9, 11), &"door", WorldData.Layer.WALL]]:
		var at: Vector2i = row[0]
		var top: StringName = row[1]
		var layer: int = row[2]
		var o: WorldItems.Outcome = Building.demolish(d, feet, inv, at)
		check(o.ok() and o.item == top and o.edits.size() == 1 and o.edits[0].layer == layer and o.edits[0].cell == at,
			"on %s: the %s on the floor piece comes down first (%s %s)" % [at, top, o.item, o.why])
		apply(d, o.edits)
		check(d.has_floor_piece(at) and Walls.kind_at(d, at) == Walls.KIND_NONE and not Movement.is_blocked(d, at),
			"on %s: the floor piece stays, open ground again" % at)
		var now_built: StringName = Building.built_at(d, at)[0]
		check_eq(now_built, Building.STONE_FLOOR, "on %s: the floor piece is what is built there now" % at)
	check(d.content_hash() != hash0, "the world changed")
	for at2: Vector2i in [Vector2i(11, 9), Vector2i(9, 9), Vector2i(11, 11), Vector2i(9, 11)]:
		var o2: WorldItems.Outcome = Building.demolish(d, feet, inv, at2)
		check(o2.ok() and o2.item == &"stone_floor" and o2.edits.size() == 1 and o2.edits[0].layer == WorldData.Layer.FLOOR_PIECE
			and o2.edits[0].value == WorldData.FLOOR_PIECE_NONE, "on %s: a later right-click takes the floor piece up" % at2)
		apply(d, o2.edits)
		check_eq(Building.demolish(d, feet, inv, at2).why, Building.WHY_NOT_BUILT, "on %s: then nothing is built" % at2)
	check_eq([inv.count_of(&"stone_wall"), inv.count_of(&"door"), inv.count_of(&"lantern"), inv.count_of(&"stone_floor")],
		[1, 2, 1, 4], "each piece refunds its own item (Config.BUILD_REFUND each)")
	check_eq(d.floor_piece_count(), 0, "no floor piece left")
	# A full inventory: the wall's piece, then the floor's, at the feet.
	lay(d, Vector2i(11, 9))
	put(d, Vector2i(11, 9), Walls.KIND_STONE)
	var full: Inventory = Inventory.new()
	for i: int in full.size():
		full.add(&"sword", 1)
	var w1: WorldItems.Outcome = Building.demolish(d, feet, full, Vector2i(11, 9))
	apply(d, w1.edits)
	var f1: WorldItems.Outcome = Building.demolish(d, feet, full, Vector2i(11, 9))
	apply(d, f1.edits)
	var dropped: PackedStringArray = []
	for dr: WorldData.Drop in d.drops_at(Aim.feet_cell(feet)):
		dropped.append(String(dr.item))
	check(w1.ok() and f1.ok() and dropped == PackedStringArray(["stone_wall", "stone_floor"]),
		"a full inventory: the wall's piece, then the floor's, lie at the feet (%s)" % ", ".join(dropped))
	check(not d.has_floor_piece(Vector2i(11, 9)) and Walls.kind_at(d, Vector2i(11, 9)) == Walls.KIND_NONE, "both gone")
	# In a doorway a torch or a station taken back lies beside it as a wall's piece does: F there works the door.
	var tile: Vector2i = Aim.feet_cell(feet)
	put(d, tile, Walls.KIND_DOOR_OPEN)
	d.set_value(WorldData.Layer.PLACEABLE, tile + Vector2i(1, 0), WorldData.PLACEABLE_TORCH)
	var t1: WorldItems.Outcome = Building.demolish(d, feet, full, tile + Vector2i(1, 0))
	var had: int = d.drops_at(tile).size()
	apply(d, t1.edits)
	check(t1.ok() and t1.item == &"torch" and d.drops_at(tile).size() == had, "taken back from a doorway: not into it (%s)" % t1.why)


func _check_demolish() -> void:
	var d: WorldData = _plain()
	var feet: Vector2 = on(Vector2i(10, 10))
	put(d, Vector2i(11, 9), Walls.KIND_STONE)
	put(d, Vector2i(9, 9), Walls.KIND_DOOR_OPEN)
	lay(d, Vector2i(9, 11))
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(11, 11), WorldData.PLACEABLE_LANTERN)
	put(d, Vector2i(10, 8), Walls.KIND_ROCK)
	var inv: Inventory = Inventory.new()
	check_eq(Building.demolish(d, feet, inv, Vector2i(10, 9)).why, Building.WHY_NATURAL, "a dungeon wall's face: mined, not taken down")
	put(d, Vector2i(10, 8), Walls.KIND_NONE)
	check_eq(Building.demolish(d, feet, inv, Vector2i(10, 11)).why, Building.WHY_NOT_BUILT, "nothing built")
	check_eq(Building.demolish(d, feet, inv, Vector2i(10, 12)).why, WorldItems.WHY_REACH, "out of reach")
	# [aimed tile, piece back, the tile that changes]
	for row: Array in [[Vector2i(11, 10), &"stone_wall", Vector2i(11, 9)], [Vector2i(9, 9), &"door", Vector2i(9, 9)],
			[Vector2i(9, 11), &"stone_floor", Vector2i(9, 11)], [Vector2i(11, 11), &"lantern", Vector2i(11, 11)]]:
		var at: Vector2i = row[0]
		var o: WorldItems.Outcome = Building.demolish(d, feet, inv, at)
		var where: Vector2i = row[2]
		var piece: StringName = row[1]
		check(o.ok() and o.item == piece and o.count == Config.BUILD_REFUND and o.edits.size() == 1 and o.edits[0].cell == where,
			"right-click on %s takes the %s down (%s)" % [at, row[1], o.why])
		apply(d, o.edits)
	check_eq([inv.count_of(&"stone_wall"), inv.count_of(&"door"), inv.count_of(&"stone_floor"), inv.count_of(&"lantern")],
		[1, 1, 1, 1], "one piece of each back")
	check(Walls.kind_at(d, Vector2i(11, 9)) == 0 and Walls.kind_at(d, Vector2i(9, 9)) == 0 and not d.has_floor_piece(Vector2i(9, 11))
		and d.get_value(WorldData.Layer.PLACEABLE, Vector2i(11, 11)) == 0, "all gone")
	# M7-fix (README "M7-fix 철거"): a full inventory takes it down too; the piece lies at the feet (M7b refused: someone
	# walled in with a full inventory could not get out).
	put(d, Vector2i(11, 9), Walls.KIND_STONE)
	var full: Inventory = Inventory.new()
	for i: int in full.size():
		full.add(&"sword", 1)
	var fo: WorldItems.Outcome = Building.demolish(d, feet, full, Vector2i(11, 9))
	check(fo.ok() and fo.edits.size() == 2 and fo.edits[1].drop != null and fo.edits[1].drop.item == &"stone_wall"
		and fo.edits[1].drop.count == Config.BUILD_REFUND and fo.edits[1].drop.cell() == Aim.feet_cell(feet),
		"a full inventory: taken down, the piece a drop at the feet (%s)" % fo.why)
	apply(d, fo.edits)
	check(Walls.kind_at(d, Vector2i(11, 9)) == Walls.KIND_NONE and d.drops_at(Aim.feet_cell(feet)).size() == 1,
		"the wall gone, the drop there")
	check_eq(full.count_of(&"sword"), full.size(), "the inventory as it was")
	put(d, Vector2i(11, 9), Walls.KIND_STONE)
	# Standing in an open doorway: the piece lies beside it (F in a doorway works the door, nobody could pick it up there).
	var door: WorldData = _plain()
	put(door, Vector2i(10, 9), Walls.KIND_DOOR_OPEN)
	for stand: Vector2i in [Vector2i(10, 9), Vector2i(10, 10)]:
		put(door, Vector2i(11, 9), Walls.KIND_STONE)
		var by: WorldItems.Outcome = Building.demolish(door, on(stand), full, Vector2i(11, 9))
		if not check(by.ok() and by.edits.size() == 2, "in the doorway on %s: the wall comes down (%s)" % [stand, by.why]):
			continue
		apply(door, by.edits)
		var lies: Vector2i = by.edits[1].drop.cell()
		check(Building.door_cell(door, lies) == Walls.NO_CELL and not Movement.is_blocked(door, lies) \
			and WorldItems.pickup(door, on(lies + Vector2i(0, 1)), "miner", Inventory.new(), lies).item == &"stone_wall",
			"its piece lies beside the doorway (%s), and F takes it" % lies)
	# Anyone's: another class, the same wall.
	check(Building.demolish(d, on(Vector2i(12, 10)), Inventory.new(), Vector2i(11, 9)).ok(), "anyone takes any piece down")
	# Which piece a right-click on a face tile with a floor piece takes: the wall above first (built_at's order), then the
	# floor piece.
	var pr: WorldData = _plain()
	put(pr, Vector2i(5, 5), Walls.KIND_STONE)
	lay(pr, Vector2i(5, 6))
	var first: WorldItems.Outcome = Building.demolish(pr, on(Vector2i(6, 7)), Inventory.new(), Vector2i(5, 6))
	check(first.ok() and first.item == &"stone_wall" and first.edits[0].cell == Vector2i(5, 5),
		"a face tile with a floor piece: the wall above comes down first (%s)" % first.item)
	apply(pr, first.edits)
	var second: WorldItems.Outcome = Building.demolish(pr, on(Vector2i(6, 7)), Inventory.new(), Vector2i(5, 6))
	check(second.ok() and second.item == &"stone_floor" and second.edits[0].cell == Vector2i(5, 6), "then the floor piece")
	_check_demolish_top_first()
	# M7-fix: an open door right below a wall leaves that wall's face on its tile, which blocks: it comes down only as a
	# closing door would (nobody in it, no other player within the clearance).
	var dw: WorldData = _plain()
	put(dw, Vector2i(10, 9), Walls.KIND_STONE)
	put(dw, Vector2i(10, 10), Walls.KIND_DOOR_OPEN)
	var in_door: Vector2 = on(Vector2i(10, 10))
	check(Movement.can_stand(dw, in_door), "someone can stand in the open door (a doorway)")
	var from: Vector2 = on(Vector2i(11, 10))
	check_eq(Building.demolish(dw, from, Inventory.new(), Vector2i(10, 10), [in_door] as Array[Vector2]).why,
		Building.WHY_DOORWAY, "taking down an open door under a wall with someone in it: refused (its tile would block)")
	check_eq(Building.demolish(dw, from, Inventory.new(), Vector2i(10, 10), [] as Array[Vector2],
		[on(Vector2i(10, 11))] as Array[Vector2]).why, Building.WHY_NEAR, "another player just below it: someone is too close")
	var gone: WorldItems.Outcome = Building.demolish(dw, from, Inventory.new(), Vector2i(10, 10))
	check(gone.ok() and gone.item == &"door", "nobody near: it comes down")
	apply(dw, gone.edits)
	check(Movement.is_blocked(dw, Vector2i(10, 10)), "its tile is the wall's face now (blocks)")
	var dw2: WorldData = _plain()
	put(dw2, Vector2i(10, 10), Walls.KIND_DOOR_OPEN)
	check(Building.demolish(dw2, from, Inventory.new(), Vector2i(10, 10), [in_door] as Array[Vector2]).ok(),
		"an open door with no wall above: its tile opens, nothing to check")


# --- doors ---------------------------------------------------------------------------------------------

func _check_doors() -> void:
	var d: WorldData = _plain()
	put(d, Vector2i(10, 9), Walls.KIND_DOOR)
	var feet: Vector2 = on(Vector2i(11, 11))
	check_eq(Building.door_cell(d, Vector2i(10, 10)), Vector2i(10, 9), "its face tile reaches the door")
	check_eq(Building.door_cell(d, Vector2i(10, 9)), Vector2i(10, 9), "the door tile")
	check_eq(Building.door_cell(d, Vector2i(10, 11)), Walls.NO_CELL, "below the face: no door")
	var o: WorldItems.Outcome = Building.toggle_door(d, feet, Vector2i(10, 10))
	check(o.ok() and o.item == &"open", "F on the face opens it")
	apply(d, o.edits)
	check(Walls.is_open_door(d, Vector2i(10, 9)) and not Movement.is_blocked(d, Vector2i(10, 10)), "open: the doorway is free")
	# An open door is still a wall: nothing goes on it or its doorway (a torch, a debug drop, a death bag).
	for c0: Vector2i in [Vector2i(10, 9), Vector2i(10, 10)]:
		var near: Vector2 = on(c0 + Vector2i(1, 0))
		check_eq(WorldItems.place(d, near, inv_with([[&"torch", 1]]), 0, c0).why, WorldItems.WHY_NOT_OPEN, "no torch on %s" % c0)
		check_eq(WorldItems.drop(d, near, inv_with([[&"stone_a", 1]]), 0, 0, c0).why, WorldItems.WHY_BLOCKED, "no drop on %s" % c0)
		check(not WorldItems.bag_spot_ok(d, c0), "no death bag on %s" % c0)
	var bodies: Array[Vector2] = [on(Vector2i(10, 10))]
	check_eq(Building.toggle_door(d, feet, Vector2i(10, 10), bodies).why, Building.WHY_DOORWAY, "someone in the doorway: not closed")
	check_eq(Building.toggle_door(d, on(Vector2i(10, 10)), Vector2i(10, 9)).why, Building.WHY_DOORWAY,
		"the closer's own feet in the doorway: not closed")
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(10, 9), WorldData.PLACEABLE_BAG)
	check_eq(Building.toggle_door(d, feet, Vector2i(10, 10)).why, Building.WHY_DOORWAY, "a death bag in the doorway: not closed")
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(10, 9), 0)
	var c: WorldItems.Outcome = Building.toggle_door(d, on(Vector2i(9, 11)), Vector2i(10, 10))
	check(c.ok() and c.item == &"closed", "another player closes it (anyone, Config.DOOR_ANYONE)")
	apply(d, c.edits)
	check(Movement.is_blocked(d, Vector2i(10, 9)) and Movement.is_blocked(d, Vector2i(10, 10)), "closed: blocks again")
	check_eq(Building.toggle_door(d, feet, Vector2i(12, 10)).why, Building.WHY_NO_DOOR, "no door there")
	check_eq(Building.toggle_door(d, on(Vector2i(10, 13)), Vector2i(10, 10)).why, WorldItems.WHY_REACH, "out of reach")


# --- mining ----------------------------------------------------------------------------------------------

func _check_mining() -> void:
	# M7-fix: the pickaxe aimed at an open door or its doorway attacks (open ground, Walls.blocks false): the miner hits a
	# heretic standing there. A closed door is still a mining swing ("too hard").
	var od: WorldData = _plain()
	put(od, Vector2i(10, 10), Walls.KIND_DOOR_OPEN)
	for item: StringName in [&"pickaxe", &"pickaxe_t1"]:
		check(not Combat.is_mining_swing(od, item, Vector2i(10, 10)) and not Combat.is_mining_swing(od, item, Vector2i(10, 11)),
			"%s at an open door and its doorway: an attack, no mining" % item)
	put(od, Vector2i(10, 10), Walls.KIND_DOOR)
	check(Combat.is_mining_swing(od, &"pickaxe", Vector2i(10, 10)) and Combat.is_mining_swing(od, &"pickaxe", Vector2i(10, 11)),
		"a closed door and its face: a mining swing (too hard)")
	put(od, Vector2i(10, 10), Walls.KIND_DOOR_OPEN)
	var oa: Arena = Arena.new()
	oa.setup(od, 1)
	oa.spawning = false
	var hh: HereticSim = oa.spawn_heretic(on(Vector2i(10, 11)))
	var miner: Player = Player.new()
	miner.setup(od, "miner", on(Vector2i(10, 12)), Config.SPAWN_FACING)
	_nodes.append(miner)
	var hp0: int = hh.hp
	oa.player_attack(miner, &"pickaxe", Combat.aim_code(hh.pos - miner.sim_position), [miner] as Array[Player])
	check(hh.hp < hp0, "the miner's pickaxe hits a heretic in the open doorway (%d -> %d)" % [hp0, hh.hp])
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var f: Vector2i = Aim.feet_cell(DungeonGen.arrival_point(d))
	# A built wall in the arrival room: a pickaxe swing at it or its face does nothing.
	var c: Vector2i = f + Vector2i(1, 1)
	put(d, c, Walls.KIND_STONE)
	var before: String = d.content_hash()
	var r: Mining.Result = Mining.strike(d, on(f), "paladin", Inventory.new(), c)
	check_eq(r.why, Mining.WHY_BUILT, "a pickaxe at a built wall: it is taken down, not mined")
	var r2: Mining.Result = Mining.strike(d, on(f + Vector2i(1, 2) + Vector2i(1, 0)), "miner", Inventory.new(), c + DOWN)
	check_eq(r2.why, Mining.WHY_BUILT, "the miner at its face: the same")
	check_eq(d.content_hash(), before, "nothing changed")
	# The miner's 3x3 on rock next to a built wall skips the built one.
	var rock: Vector2i = Walls.NO_CELL
	for w: Vector2i in Walls.wall_cells(d):
		if Walls.kind_at(d, w) == Walls.KIND_ROCK and Walls.ore_at(d, w) == 0 and Walls.is_face(d, w + DOWN) \
				and not Movement.is_blocked(d, w + DOWN + DOWN) and Walls.kind_at(d, w + Vector2i(1, 0)) == Walls.KIND_ROCK \
				and Walls.hardness(d, w + Vector2i(1, 0)) == Config.HARDNESS_ROCK:
			rock = w
			break
	if check(rock != Walls.NO_CELL, "a rock to mine"):
		put(d, rock + Vector2i(1, 0), Walls.KIND_STONE)  # past the rules: a built wall inside the 3x3
		var r3: Mining.Result = Mining.strike(d, on(rock + DOWN + DOWN), "miner", Inventory.new(), rock + DOWN)
		check(r3.ok() and not r3.hit.has(rock + Vector2i(1, 0)), "the 3x3 skips the built wall")
		for e: EditLog.WorldEdit in r3.edits:
			check(e.cell != rock + Vector2i(1, 0), "no edit on the built wall")


# --- fields and the altar ----------------------------------------------------------------------------------

func _check_fields_and_altar() -> void:
	var d: WorldData = _seed_world()
	var c: Vector2i = Vector2i(66, 51)
	check_eq(Farming.till_refusal(d, on(Vector2i(66, 52)), c), "", "grass in the light: tillable")
	lay(d, c)
	check_eq(Farming.till_refusal(d, on(Vector2i(66, 52)), c), Farming.WHY_NO_GROUND, "a floor piece: no tilling")
	put(d, c, Walls.KIND_STONE)
	check_eq(Farming.till_refusal(d, on(Vector2i(66, 52)), c), Farming.WHY_NO_GROUND, "a wall on a floor piece: no tilling")
	put(d, c, Walls.KIND_NONE)
	lay(d, c, false)
	# The altar may not go down on built walls or doors, nor leave a spawn slot walled in (above); on a floor piece it may.
	apply(d, AltarMove.pickup_edits(d))
	var rect: Rect2i = Rect2i(40, 40, 3, 3)
	check_eq(AltarMove.place_refusal(d, rect), "", "the bare spot")
	put(d, Vector2i(41, 41), Walls.KIND_DOOR_OPEN)
	check_eq(AltarMove.place_refusal(d, rect), AltarMove.WHY_NOT_OPEN, "not over an (open) door")
	put(d, Vector2i(41, 41), Walls.KIND_NONE)
	lay(d, Vector2i(41, 41))
	check_eq(AltarMove.place_refusal(d, rect), "", "over a floor piece")
	put(d, Vector2i(41, 39), Walls.KIND_STONE)
	check_eq(AltarMove.place_refusal(d, rect), AltarMove.WHY_NOT_OPEN, "not where a wall's face hangs (it blocks)")
	put(d, Vector2i(41, 39), Walls.KIND_NONE)
	# A spawn slot inside a wall: no room around it.
	var slot: Vector2i = Aim.feet_cell(AltarMove.slot_feet(rect)[0])
	put(d, slot, Walls.KIND_STONE)
	check_eq(AltarMove.place_refusal(d, rect), AltarMove.WHY_SLOTS, "a spawn slot on a wall: no room")
	put(d, slot, Walls.KIND_NONE)
	# The set-down search goes around built walls.
	for x: int in range(38, 46):
		for y: int in range(38, 46):
			put(d, Vector2i(x, y), Walls.KIND_STONE)
	var down: Rect2i = AltarMove.set_down_rect(d, on(Vector2i(41, 41)))
	var clear: bool = down.has_area()
	for y2: int in range(down.position.y, down.end.y):
		for x2: int in range(down.position.x, down.end.x):
			clear = clear and not Movement.is_blocked(d, Vector2i(x2, y2))
	check(clear, "the set-down search finds a footprint clear of the walls (%s)" % down)


## M7-rf (the human's decision: floor pieces on the floor side, WorldData.Layer.FLOOR_PIECE): what else stands on a floor
## piece as before (stations, the chest, the altar above; the lantern in _check_rules), purification under one keeps it, the
## dungeon takes them (a wall on one there too), the content hash (a world without floor pieces hashes as before: the
## generators' golden hashes; a floor piece under a wall is part of the world) and the snapshot (walls on floors round trip).
func _check_floor_layer() -> void:
	var d: WorldData = _seed_world()
	# A workbench (3x1) and the chest (3x1, in the light) over floor pieces.
	for x: int in range(62, 65):
		lay(d, Vector2i(x, 51))
		lay(d, Vector2i(x, 44))
	var wb: WorldItems.Outcome = WorldItems.place(d, on(Vector2i(63, 52)), inv_with([[&"workbench", 1]]), 0, Vector2i(63, 51))
	check(wb.ok(), "a workbench over floor pieces (%s)" % wb.why)
	apply(d, wb.edits)
	var ch: WorldItems.Outcome = WorldItems.place(d, on(Vector2i(63, 43)), inv_with([[&"storage_chest", 1]]), 0, Vector2i(63, 44))
	check(ch.ok(), "the chest over floor pieces (%s)" % ch.why)
	apply(d, ch.edits)
	var kept: int = 0
	for x2: int in range(62, 65):
		kept += 1 if d.has_floor_piece(Vector2i(x2, 51)) and d.has_floor_piece(Vector2i(x2, 44)) else 0
	check_eq(kept, 3, "the floor pieces stay under the workbench and the chest")
	# R82 (start-11): a right-click puts the workbench back into the inventory; the floor piece stays under where it stood.
	var back_inv: Inventory = Inventory.new()
	var rug: WorldItems.Outcome = Building.demolish(d, on(Vector2i(63, 52)), back_inv, Vector2i(63, 51))
	if check(rug.ok() and rug.item == &"workbench", "a right-click on the workbench takes it back (%s %s)" % [rug.item, rug.why]):
		apply(d, rug.edits)
	check(back_inv.count_of(&"workbench") == 1 and d.has_floor_piece(Vector2i(63, 51))
		and d.get_value(WorldData.Layer.PLACEABLE, Vector2i(63, 51)) == WorldData.PLACEABLE_NONE,
		"into the inventory, the floor piece stays")
	# The chest: only empty (R82).
	d.chest_at(Vector2i(63, 44)).slots[0] = ItemStack.new(&"stone_a", 1, ItemDB.normalize_grade(&"stone_a"))
	check_eq(Building.demolish(d, on(Vector2i(63, 43)), Inventory.new(), Vector2i(63, 44)).why, WorldItems.WHY_CHEST_HOLDS,
		"a chest that holds something stays")
	d.chest_at(Vector2i(63, 44)).slots[0] = null
	var box: WorldItems.Outcome = Building.demolish(d, on(Vector2i(63, 43)), Inventory.new(), Vector2i(63, 44))
	check(box.ok() and box.item == &"storage_chest" and box.edits.size() >= 2, "an empty chest comes back whole (%s)" % box.why)
	# On a floor piece: a death bag and the altar stay (WHY_ON_TOP); a torch, the stations and an empty chest come back (R82).
	var stands: WorldData = _plain()
	var sf: Vector2 = on(Vector2i(10, 10))
	for p: int in [WorldData.PLACEABLE_TORCH, WorldData.PLACEABLE_BAG, WorldData.PLACEABLE_WORKBENCH, WorldData.PLACEABLE_ANVIL,
			WorldData.PLACEABLE_RELIC, WorldData.PLACEABLE_ALCHEMY, WorldData.PLACEABLE_CHEST, WorldData.PLACEABLE_ALTAR]:
		lay(stands, Vector2i(11, 10))
		stands.set_value(WorldData.Layer.PLACEABLE, Vector2i(11, 10), p)
		var o_p: WorldItems.Outcome = Building.demolish(stands, sf, Inventory.new(), Vector2i(11, 10))
		var stays: bool = p == WorldData.PLACEABLE_BAG or p == WorldData.PLACEABLE_ALTAR
		check((o_p.why == Building.WHY_ON_TOP if stays else o_p.ok() and o_p.item == WorldItems.item_placing(p))
			and stands.has_floor_piece(Vector2i(11, 10)),
			"a %s on a floor piece: %s (%s)" % [WorldData.PLACEABLE_NAMES[p], "stays" if stays else "comes back", o_p.why])
		stands.set_value(WorldData.Layer.PLACEABLE, Vector2i(11, 10), WorldData.PLACEABLE_NONE)
	var bare: WorldItems.Outcome = Building.demolish(stands, sf, Inventory.new(), Vector2i(11, 10))
	check(bare.ok() and bare.item == &"stone_floor", "once it is gone (a bag picked up): the floor piece comes up (%s)" % bare.why)
	stands.set_value(WorldData.Layer.PLACEABLE, Vector2i(11, 11), WorldData.PLACEABLE_TORCH)
	check_eq(Building.demolish(stands, sf, Inventory.new(), Vector2i(11, 11)).item, &"torch",
		"R82: a torch with no floor piece under it comes back too")
	# Torches that touch are one each: a row over a full chest and down its right side. One taken back leaves the others and the chest.
	var lit: WorldData = _plain()
	for x3: int in Config.CHEST_FOOTPRINT.x:
		lit.set_value(WorldData.Layer.PLACEABLE, Vector2i(9 + x3, 10), WorldData.PLACEABLE_CHEST)
	lit.chest_at(Vector2i(9, 10)).slots[0] = ItemStack.new(&"stone_a", 5, ItemDB.normalize_grade(&"stone_a"))
	var ring: Array[Vector2i] = [Vector2i(9 + Config.CHEST_FOOTPRINT.x, 10)]
	for x3: int in Config.CHEST_FOOTPRINT.x + 1:
		ring.append(Vector2i(9 + x3, 9))
	for t3: Vector2i in ring:
		lit.set_value(WorldData.Layer.PLACEABLE, t3, WorldData.PLACEABLE_TORCH)
	var one: WorldItems.Outcome = Building.demolish(lit, on(Vector2i(10, 8)), Inventory.new(), Vector2i(10, 9))
	if check(one.ok() and one.item == &"torch" and one.edits.size() == 1, "one torch of a row comes back alone (%s, %d edits)" % [one.why, one.edits.size()]):
		apply(lit, one.edits)
	var still: int = 0
	for t3: Vector2i in ring:
		still += 1 if lit.get_value(WorldData.Layer.PLACEABLE, t3) == WorldData.PLACEABLE_TORCH else 0
	check_eq(still, ring.size() - 1, "the other torches stay")
	check(lit.footprint_at(Vector2i(9, 10)).size == Config.CHEST_FOOTPRINT and WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(lit)) != null,
		"the full chest beside them stays, and the world still reads")
	# Purification under a floor piece keeps the piece (the FLOOR byte's ash becomes grass, the floor piece's byte stays).
	var ash: Vector2i = Walls.NO_CELL
	for i: int in d.size.x * d.size.y:
		var t: Vector2i = Vector2i(i % d.size.x, i / d.size.x)
		if d.terrain_at(t) == Terrain.ASH and Purify.is_corrupted(d, t) and d.get_value(WorldData.Layer.PLACEABLE, t) == 0 \
				and d.get_value(WorldData.Layer.VEGETATION, t) == 0:
			ash = t
			break
	if check(ash != Walls.NO_CELL, "an ash tile"):
		check_eq(Building.refusal(d, on(ash + DOWN), &"stone_floor", ash, 9), "", "a floor piece on ash (M7-fix: allowed)")
		apply(d, Building.build(d, on(ash + DOWN), inv_with([[&"stone_floor", 4]]), 0, ash).edits)
		check(d.has_floor_piece(ash), "laid on the ash")
		apply(d, Purify.edits_for(d, [ash] as Array[Vector2i]))
		check(d.has_floor_piece(ash) and d.terrain_at(ash) == Terrain.GRASS and not Purify.is_corrupted(d, ash),
			"purified under the floor piece: grass and clean, the floor piece kept")
	# The dungeon: a floor piece on its floor, a wall on it.
	var dun: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var arrival: Vector2 = DungeonGen.arrival_point(dun)
	var f: Vector2i = Aim.feet_cell(arrival)
	var dinv: Inventory = inv_with([[&"stone_floor", 4], [&"stone_wall", 4]])
	var df: WorldItems.Outcome = Building.build(dun, arrival, dinv, 0, f + Vector2i(1, 1))
	apply(dun, df.edits)
	var dw: WorldItems.Outcome = Building.build(dun, arrival, dinv, 1, f + Vector2i(1, 1))
	apply(dun, dw.edits)
	check(df.ok() and dw.ok() and dun.has_floor_piece(f + Vector2i(1, 1)) and Walls.is_built(dun, f + Vector2i(1, 1))
		and df.count == 2 and dw.count == 2, "the dungeon: a floor piece (2), a wall on it (2) (%s / %s)" % [df.why, dw.why])
	# The content hash: a world without floor pieces hashes as before (the golden hash); a floor piece is in the world.
	var g: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	check_eq(g.content_hash(), SurfaceGen.GOLDEN_HASH, "a generated world hashes as before (no floor piece: M1-M7's six layers)")
	var plain_hash: String = g.content_hash()
	lay(g, Vector2i(66, 51))
	var floor_hash: String = g.content_hash()
	put(g, Vector2i(66, 51), Walls.KIND_STONE)
	var wall_on_floor: String = g.content_hash()
	lay(g, Vector2i(66, 51), false)
	var wall_only: String = g.content_hash()
	put(g, Vector2i(66, 51), Walls.KIND_NONE)
	check(floor_hash != plain_hash and wall_on_floor != floor_hash and wall_only != wall_on_floor and wall_only != plain_hash,
		"the hash tells a floor piece, a wall on it and the wall alone apart")
	check_eq(g.content_hash(), plain_hash, "all taken up: as before")
	g.set_value(WorldData.Layer.FLOOR_PIECE, Vector2i(5, 5), WorldData.FLOOR_PIECE_STONE)
	var at_a: String = g.content_hash()
	g.set_value(WorldData.Layer.FLOOR_PIECE, Vector2i(5, 5), 0)
	g.set_value(WorldData.Layer.FLOOR_PIECE, Vector2i(6, 5), WorldData.FLOOR_PIECE_STONE)
	check(at_a != g.content_hash(), "where the floor piece lies is in the hash")
	g.set_value(WorldData.Layer.FLOOR_PIECE, Vector2i(6, 5), 0)
	# The snapshot: walls and a door standing on floor pieces, an open door over one, a lone floor piece.
	var s: WorldData = _seed_world()
	for x3: int in range(64, 69):
		lay(s, Vector2i(x3, 52))
		put(s, Vector2i(x3, 52), Walls.KIND_STONE)
	put(s, Vector2i(66, 52), Walls.KIND_DOOR)
	lay(s, Vector2i(70, 52))
	put(s, Vector2i(70, 52), Walls.KIND_DOOR_OPEN)
	lay(s, Vector2i(70, 53))
	lay(s, Vector2i(72, 55))
	var raw: PackedByteArray = WorldSnapshot.raw_bytes(s)
	check_eq(raw.decode_u8(20), 7, "the snapshot's header counts seven layers")
	var back: WorldData = WorldSnapshot.decode_raw(raw)
	check(back != null and back.content_hash() == s.content_hash() and back.floor_piece_count() == 8
		and Walls.is_door(back, Vector2i(66, 52)) and back.has_floor_piece(Vector2i(66, 52))
		and Walls.is_open_door(back, Vector2i(70, 52)) and back.has_floor_piece(Vector2i(70, 53)),
		"a snapshot with walls and doors on floor pieces round trips (the same hash, 8 floor pieces)")
	var bad: PackedByteArray = raw.duplicate()
	bad[WorldSnapshot.HEADER_SIZE + WorldData.Layer.FLOOR_PIECE * s.size.x * s.size.y + 100] = WorldData.FLOOR_PIECE_NAMES.size()
	check(WorldSnapshot.decode_raw(bad) == null, "a floor piece value that is no floor piece: refused")
	var packed: WorldSnapshot.Packed = WorldSnapshot.encode(s)
	var un: WorldData = WorldSnapshot.unpack(packed.bytes, packed.raw_size)
	check(un != null and un.content_hash() == s.content_hash(), "packed and unpacked: the same")


## M7-rf review: the other side of PROVISIONAL Config.BUILD_FLOOR_UNDER_WALL (README "M7-rf 벽 아래 바닥"), through the
## Building.floor_under_wall hook: turned on, a floor piece slides under a standing wall, a closed door, an open door and onto
## a wall's face tile (one FLOOR_PIECE edit each, the wall's byte untouched); the view counts the tile once; right-click takes
## the wall or door first, then the floor piece (each its own piece back); the snapshot carries both. Put back after.
func _check_floor_under_wall_on() -> void:
	Building.floor_under_wall = true
	var d: WorldData = _plain()
	put(d, Vector2i(9, 11), Walls.KIND_STONE)  # its face (9, 12)
	put(d, Vector2i(10, 10), Walls.KIND_DOOR)  # its doorway (10, 11)
	put(d, Vector2i(11, 11), Walls.KIND_DOOR_OPEN)  # its doorway (11, 12)
	var view: BuildView = BuildView.new()
	_nodes.append(view)
	view.setup(d)
	var inv: Inventory = inv_with([[&"stone_floor", 40]])
	var laid: int = 0
	for c: Vector2i in [Vector2i(9, 11), Vector2i(9, 12), Vector2i(10, 10), Vector2i(10, 11), Vector2i(11, 11)]:
		var before: int = d.get_value(WorldData.Layer.WALL, c)
		var o: WorldItems.Outcome = Building.build(d, on(c + Vector2i(1, 0)), inv, 0, c)  # a floor piece checks no body
		check(o.ok() and o.edits.size() == 1 and o.edits[0].layer == WorldData.Layer.FLOOR_PIECE and o.edits[0].cell == c,
			"switch on: a floor piece slides under / onto %s (%s)" % [c, o.why])
		apply(d, o.edits)
		view.update_cell(c)
		laid += 1 if d.has_floor_piece(c) and d.get_value(WorldData.Layer.WALL, c) == before else 0
	check_eq(laid, 5, "switch on: five floor pieces down, every wall byte as it was")
	check_eq(view.verify(), {"built": 5, "mismatches": 0} as Dictionary[String, int],
		"switch on: the view counts a wall and its floor piece as one tile (3 walls on floor pieces + 2 floors alone: 5)")
	var raw: PackedByteArray = WorldSnapshot.raw_bytes(d)
	var back: WorldData = WorldSnapshot.decode_raw(raw)
	check(back != null and back.content_hash() == d.content_hash() and back.floor_piece_count() == 5,
		"switch on: the snapshot carries the floor pieces under the walls")
	# [aimed tile, what comes down]: the face tile and the doorway aim at the wall or door above first.
	for row: Array in [[Vector2i(9, 12), &"stone_wall"], [Vector2i(9, 12), &"stone_floor"], [Vector2i(9, 11), &"stone_floor"],
			[Vector2i(10, 11), &"door"], [Vector2i(10, 10), &"stone_floor"], [Vector2i(10, 11), &"stone_floor"],
			[Vector2i(11, 11), &"door"], [Vector2i(11, 11), &"stone_floor"], [Vector2i(11, 12), &""]]:
		var at: Vector2i = row[0]
		var want: StringName = row[1]
		var o2: WorldItems.Outcome = Building.demolish(d, on(at + Vector2i(1, 0)), Inventory.new(), at)
		check(o2.item == want and (o2.ok() or (want.is_empty() and o2.why == Building.WHY_NOT_BUILT)),
			"switch on: a right-click on %s takes %s (%s %s)" % [at, want if not want.is_empty() else &"nothing", o2.item, o2.why])
		apply(d, o2.edits)
		for e: EditLog.WorldEdit in o2.edits:
			view.update_cell(e.cell)
	check(d.floor_piece_count() == 0 and Walls.wall_cells(d).is_empty(), "switch on: everything taken down, a piece a click")
	check_eq(view.verify(), {"built": 0, "mismatches": 0} as Dictionary[String, int], "switch on: the view has nothing left")
	Building.floor_under_wall = Config.BUILD_FLOOR_UNDER_WALL
	check(not Building.floor_under_wall, "the switch is back off")


# --- the build view -------------------------------------------------------------------------------------------

func _check_view() -> void:
	var d: WorldData = _plain()
	# A 5x4 room: walls round, a door south, a floor inside, an L of walls elsewhere.
	for x: int in range(2, 7):
		put(d, Vector2i(x, 2), Walls.KIND_STONE)
		put(d, Vector2i(x, 5), Walls.KIND_STONE)
	for y: int in range(3, 5):
		put(d, Vector2i(2, y), Walls.KIND_STONE)
		put(d, Vector2i(6, y), Walls.KIND_STONE)
	put(d, Vector2i(4, 5), Walls.KIND_DOOR)
	lay(d, Vector2i(3, 4))
	lay(d, Vector2i(4, 2))  # M7-rf: under the north wall's middle (the wall's parts are the same)
	put(d, Vector2i(10, 10), Walls.KIND_STONE)
	put(d, Vector2i(11, 10), Walls.KIND_STONE)
	put(d, Vector2i(10, 11), Walls.KIND_STONE)
	check_eq(BuildView.mask_of(d, Vector2i(2, 2)), 2 | 4, "the room's north-west corner: east and south")
	check_eq(BuildView.mask_of(d, Vector2i(4, 2)), 2 | 8, "the north wall's middle: east and west")
	check_eq(BuildView.mask_of(d, Vector2i(4, 5)), 2 | 8, "the door is in the south wall (east and west)")
	check_eq(BuildView.mask_of(d, Vector2i(10, 10)), 2 | 4, "the L's corner")
	check(not BuildView.shows_face(d, Vector2i(2, 2)) and BuildView.shows_face(d, Vector2i(3, 2)),
		"the corner has a wall below (no face); the north wall's next tile shows one")
	check_eq(BuildView.face_of(d, Vector2i(3, 2)), BuildView.Face.LEFT_END, "a face with a face east of it: the left end")
	check_eq(BuildView.face_of(d, Vector2i(4, 2)), BuildView.Face.MIDDLE, "in the middle")
	check_eq(BuildView.face_of(d, Vector2i(5, 2)), BuildView.Face.RIGHT_END, "the right end")
	check_eq(BuildView.face_of(d, Vector2i(11, 10)), BuildView.Face.LONE, "a lone face")
	# Parts: top by mask, the L's inner corner dot (south-east: east and south walls, no wall between), faces and doors.
	var l_parts: Array[Array] = BuildView.wall_parts(d, Vector2i(10, 10))
	check_eq(l_parts.size(), 2, "the L corner: its top and its SE dot (no face: a wall below)")
	check_eq(l_parts[1][0], Rect2i(32, BuildView.DOTS_Y, 16, 16), "the SE dot cell")
	var door_parts: Array[Array] = BuildView.wall_parts(d, Vector2i(4, 5))
	check_eq(door_parts[door_parts.size() - 1], [Rect2i(BuildView.Face.MIDDLE * 16, BuildView.DOORS_Y, 16, 24), Vector2i(4, 6) * 16], "the closed door's face below it")
	put(d, Vector2i(4, 5), Walls.KIND_DOOR_OPEN)
	var open_parts: Array[Array] = BuildView.wall_parts(d, Vector2i(4, 5))
	check_eq(open_parts[open_parts.size() - 1][0], Rect2i((4 + BuildView.Face.MIDDLE) * 16, BuildView.DOORS_Y, 16, 24), "the open door's face (after the four closed ones)")
	check_eq(open_parts[0][0], Rect2i((2 | 8) * 16, BuildView.DOOR_OPEN_TOP_Y, 16, 16), "and its top")
	check_eq(BuildView.wall_parts(d, Vector2i(4, 2))[0][0], Rect2i((2 | 8) * 16, (4 % 3 + (2 % 2) * 3) * 16, 16, 16),
		"top by mask, its row by the tile (the stonework repeats every 3 x 2 tiles)")
	for c: Vector2i in [Vector2i(0, 0), Vector2i(5, 9), Vector2i(31, 17)]:
		check_eq(BuildView.floor_rect(d, c), Rect2i(0, BuildView.FLOORS_Y + (c.x % 4 + (c.y % 4) * 4) * 16, 16, 16),
			"a lone floor piece's row by the tile (the paving repeats every 4 x 4 tiles) (%s)" % c)
	# GameWorld: the view follows the edits.
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	w.auto_generate = false
	w.free_camera = false
	add_node(w)
	w.generate(Config.DEFAULT_SEED)
	await await_frames(1)
	check(w.builds != null and w.builds.get_parent() == w and w.builds.get_index() < w.entities.get_index()
		and w.builds.get_index() > w.decals.get_index(), "the build view: above the decals, below the entities")
	check_eq(w.builds.light_mask, Config.LIGHT_LAYER_WORLD, "lit like the ground")
	var rev: int = w.revision
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, Vector2i(66, 51), Walls.pack(Walls.KIND_STONE, 0)))
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR_PIECE, Vector2i(67, 51), WorldData.FLOOR_PIECE_STONE))
	check_eq(w.revision, rev + 2, "two edits counted")
	check_eq(w.builds.verify(), {"built": 2, "mismatches": 0} as Dictionary[String, int], "the view has both")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, Vector2i(66, 51), 0))
	check_eq(w.builds.verify(), {"built": 1, "mismatches": 0} as Dictionary[String, int], "taken down: gone from the view")
	# M7-rf: a wall on the floor piece (one tile, drawn once); taken down, the floor piece is still drawn; the floor piece
	# taken up too (the map's last built thing), the view draws again with nothing (M7b kept the last piece drawn).
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, Vector2i(67, 51), Walls.pack(Walls.KIND_STONE, 0)))
	check(w.builds.verify() == ({"built": 1, "mismatches": 0} as Dictionary[String, int]) and Walls.is_built(w.data, Vector2i(67, 51))
		and w.data.has_floor_piece(Vector2i(67, 51)), "a wall on the floor piece: one built tile, both in the data")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, Vector2i(67, 51), 0))
	check(w.builds.verify() == ({"built": 1, "mismatches": 0} as Dictionary[String, int]) and w.builds.cells.has(Vector2i(67, 51)),
		"the wall taken down: the floor piece still drawn")
	await await_frames(1)
	var draws0: int = w.builds.draws
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR_PIECE, Vector2i(67, 51), WorldData.FLOOR_PIECE_NONE))
	await await_frames(1)
	check(w.builds.verify() == ({"built": 0, "mismatches": 0} as Dictionary[String, int]) and w.builds.draws > draws0,
		"the map's last floor piece taken up: drawn again with nothing (%d -> %d draws)" % [draws0, w.builds.draws])
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(66, 52), WorldData.PLACEABLE_LANTERN))
	var fx: Dictionary[String, int] = w.fixtures.verify()
	check(fx["mismatches"] == 0 and w.fixtures.light_nodes.has(Vector2i(66, 52)), "the lantern post drawn with its light")
	var post: Node2D = w.fixtures.nodes.get(Vector2i(66, 52), null)
	check(post != null and post.position == Vector2(66 * 16 + 8, 53 * 16) and post.get_parent() == w.entities,
		"the post's node at its tile's bottom edge, among the entities (y-sorted)")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(66, 52), 0))
	check(not w.fixtures.light_nodes.has(Vector2i(66, 52)) and w.fixtures.verify()["mismatches"] == 0, "taken down: no light")


## Audit 1211 #54: the built pieces are drawn in chunks of Config.GROUND_QUADRANT tiles, each its own canvas item lit by the world light (a
## canvas item takes at most 15 lights: one item for every piece of the map left built floors and walls dark beside the torches past the
## 15th, spike RESULTS §4, like the ground's quadrants). Every floor chunk is drawn below every wall chunk and the wall chunks go in rows from
## the north, so whatever overlaps (a face hanging into the chunk below, onto its floor pieces) is drawn in the order the single item drew it;
## an edit redraws only the chunks around it.
func _check_view_chunks() -> void:
	var d: WorldData = _plain(Vector2i(40, 30))
	for y: int in range(3, 21):
		for x: int in range(3, 27):
			lay(d, Vector2i(x, y))
	for x: int in range(2, 28):
		put(d, Vector2i(x, 2), Walls.KIND_STONE)
		put(d, Vector2i(x, 7), Walls.KIND_STONE if x != 12 else Walls.KIND_DOOR)  # its faces hang over rows 8-9: the next chunk row
		put(d, Vector2i(x, 15), Walls.KIND_STONE if x != 20 else Walls.KIND_DOOR_OPEN)
	for y: int in range(3, 22):
		put(d, Vector2i(2, y), Walls.KIND_STONE)
		put(d, Vector2i(27, y), Walls.KIND_STONE)
	put(d, Vector2i(16, 6), Walls.KIND_STONE)  # a face over the border row's wall
	var view: BuildView = BuildView.new()
	add_node(view)
	view.setup(d)
	await await_frames(1)
	var q: int = Config.GROUND_QUADRANT
	var squares: Dictionary[Vector2i, bool] = {}
	for c: Vector2i in view.cells:
		squares[Vector2i(c.x / q, c.y / q)] = true
	var items: Array[Node] = view.find_children("*", "Node2D", true, false)
	var lit: int = 0
	for n: Node in items:
		lit += 1 if (n as Node2D).light_mask == Config.LIGHT_LAYER_WORLD else 0
	if not check(items.size() >= squares.size() and lit == items.size(),
			"the pieces of %d squares drawn by %d canvas items under the view (%d with the world light)" % [squares.size(),
			items.size(), lit]):
		return
	# In draw order (tree order), what each chunk draws: its tiles only, and every overlapping pair as the single item drew it.
	var drawn: Array[Array] = []
	var stray: int = 0
	var chunks: Array[Node] = []
	for n2: Node in items:
		if n2.has_method("parts"):
			chunks.append(n2)
	for ch: Node in chunks:
		var key: Vector2i = ch.get("key")
		var its: Array = ch.call("parts")
		for part: Array in its:
			var cell: Vector2i = part[2]
			stray += 0 if Vector2i(cell.x / q, cell.y / q) == key else 1
			drawn.append(part)
	var before: Array[Array] = _single_item_parts(d)
	var order: Dictionary[String, int] = {}
	for i: int in drawn.size():
		order["%s|%s" % [drawn[i][0], drawn[i][1]]] = i
	var missing: int = 0
	var swapped: int = 0
	for i2: int in before.size():
		if not order.has("%s|%s" % [before[i2][0], before[i2][1]]):
			missing += 1
			continue
		for j: int in range(i2 + 1, before.size()):
			var a2: Rect2 = before[i2][1]
			var b2: Rect2 = before[j][1]
			if a2.intersects(b2) and order.get("%s|%s" % [before[j][0], before[j][1]], -1) < order["%s|%s" % [before[i2][0], before[i2][1]]]:
				swapped += 1
	check(stray == 0 and missing == 0 and drawn.size() == before.size() and swapped == 0,
		"%d parts in %d chunks, each its own square's (%d stray), all of the single item's (%d missing, %d vs %d), overlaps in its order (%d swapped)"
		% [drawn.size(), chunks.size(), stray, missing, drawn.size(), before.size(), swapped])
	# One edit (a wall inside square (1, 1), away from its borders): only that square's chunks draw again.
	var counts: Dictionary[Node, int] = {}
	for ch2: Node in chunks:
		counts[ch2] = ch2.get("draws")
	put(d, Vector2i(12, 11), Walls.KIND_STONE)
	view.update_cell(Vector2i(12, 11))
	await await_frames(1)
	var again: Array[Vector2i] = []
	for ch3: Node in chunks:
		var now: int = ch3.get("draws")
		if now > counts[ch3]:
			again.append(ch3.get("key"))
	check(not again.is_empty() and again.all(func(k: Vector2i) -> bool: return k == Vector2i(1, 1)),
		"one edit redraws only its square's chunks (%s)" % [again])
	# Audit 1211 review: edits on a square's edge change the picture of tiles in the squares around it: a new wall under row 7 takes the
	# face off the wall above and changes its west and east neighbours' face kinds, and a floor piece two rows below a new wall
	# with nothing between reads its face (floor_mask). Every chunk whose picture changed draws again.
	var reached: Array[String] = []
	var stale: Array[String] = []
	var edge_edits: Array[Array] = [[Vector2i(16, 8), WorldData.Layer.WALL, Walls.pack(Walls.KIND_STONE, 0)],
		[Vector2i(23, 8), WorldData.Layer.WALL, Walls.pack(Walls.KIND_STONE, 0)],
		[Vector2i(30, 16), WorldData.Layer.FLOOR_PIECE, WorldData.FLOOR_PIECE_STONE],
		[Vector2i(30, 14), WorldData.Layer.WALL, Walls.pack(Walls.KIND_STONE, 0)]]
	for edit: Array in edge_edits:
		var at: Vector2i = edit[0]
		var layer: int = edit[1]
		var value: int = edit[2]
		var pictures: Dictionary[Node, String] = {}
		var drew: Dictionary[Node, int] = {}
		for ch4: Node in view.find_children("*", "Node2D", true, false):
			if ch4.has_method("parts"):
				pictures[ch4] = str(ch4.call("parts"))
				drew[ch4] = ch4.get("draws")
		d.set_value(layer, at, value)
		view.update_cell(at)
		await await_frames(1)
		for ch5: Node in pictures:
			if str(ch5.call("parts")) == pictures[ch5]:
				continue
			var key5: Vector2i = ch5.get("key")
			if key5 != BuildView.square_of(at):
				reached.append("%s>%s" % [at, key5])
			if ch5.get("draws") == drew[ch5]:
				stale.append("%s>%s" % [at, key5])
	var want: Array[String] = ["(16, 8)>(2, 0)", "(16, 8)>(1, 0)", "(23, 8)>(3, 0)", "(30, 14)>(3, 2)"]
	check(stale.is_empty() and want.all(func(s: String) -> bool: return reached.has(s)),
		"edits on squares' edges: every chunk whose picture changed drew again (%s stale; changed around: %s)" % [stale,
		reached])
	view.get_parent().remove_child(view)
	view.free()


## What the single build item drew before the chunks, in its order ([sheet rect, world rect, tile]): every floor piece from the north, then
## every built wall's parts from the north.
static func _single_item_parts(d: WorldData) -> Array[Array]:
	var list: Array[Vector2i] = []
	for y: int in d.size.y:
		for x: int in d.size.x:
			if BuildView.is_built_tile(d, Vector2i(x, y)):
				list.append(Vector2i(x, y))
	var out: Array[Array] = []
	var t: int = Config.TILE
	for c: Vector2i in list:
		if d.has_floor_piece(c):
			out.append([BuildView.floor_rect(d, c), Rect2(Vector2(c * t), Vector2(t, t)), c])
	for c2: Vector2i in list:
		if Walls.is_built(d, c2):
			for part: Array in BuildView.wall_parts(d, c2):
				var src: Rect2i = part[0]
				var at: Vector2i = part[1]
				out.append([src, Rect2(Vector2(at), Vector2(src.size)), c2])
	return out


## 2-3 (● R70): the sheet: every part a wall, door or floor piece asks for lies on it and is drawn there; between
## an open door's jambs the picture is see-through on its tile and on its face (the floor piece under it and whoever walks through are
## seen; a shut door is solid); a floor piece's edges follow its neighbours; the ghost shows the lone pieces of the sheet.
func _check_sheet() -> void:
	var sheet: Image = LightGen.to_rgba8(BuildView.sheet().get_image())
	var bounds: Rect2i = Rect2i(Vector2i.ZERO, sheet.get_size())
	var d: WorldData = _plain()
	var door: Vector2i = Vector2i(4, 5)
	for x: int in range(2, 7):
		put(d, Vector2i(x, 2), Walls.KIND_STONE)
		put(d, Vector2i(x, 5), Walls.KIND_STONE)
	put(d, Vector2i(2, 3), Walls.KIND_STONE)
	put(d, Vector2i(2, 4), Walls.KIND_STONE)
	for kind: int in [Walls.KIND_DOOR, Walls.KIND_DOOR_OPEN]:
		put(d, door, kind)
		for x: int in range(2, 7):
			for y: int in [2, 3, 4, 5]:
				var c: Vector2i = Vector2i(x, y)
				if not Walls.is_built(d, c):
					continue
				for part: Array in BuildView.wall_parts(d, c):
					var src: Rect2i = part[0]
					check(bounds.encloses(src) and sheet.get_region(src).get_used_rect().has_area(), "the wall's part %s is on the sheet (%s)" % [src, c])
		var parts: Array[Array] = BuildView.wall_parts(d, door)
		check_eq(parts.size(), 2, "the door's top and face")
		var clear: PackedInt32Array = [0, 0]
		for i: int in 2:
			var part_rect: Rect2i = parts[i][0]
			var cell: Image = sheet.get_region(part_rect)
			for y: int in cell.get_height():
				for x: int in range(8, 12):
					if cell.get_pixel(x, y).a8 < 128:
						clear[i] += 1
		var want: PackedInt32Array = [4 * 16, 4 * 24] if kind == Walls.KIND_DOOR_OPEN else [0, 0]
		check(clear == want, "%s door: %s see-through pixels in the doorway's middle (%s)" % ["open" if kind == Walls.KIND_DOOR_OPEN else "shut", clear, want])
	# Floor pieces: the edge follows the neighbours; a neighbouring wall, or its face above, carries the paving on.
	var f: Vector2i = Vector2i(14, 12)
	lay(d, f)
	check_eq(BuildView.floor_mask(d, f), 0, "a lone floor piece has four edges")
	lay(d, f + Vector2i(1, 0))
	lay(d, f + Vector2i(0, 1))
	check_eq(BuildView.floor_mask(d, f), 2 | 4, "floor pieces east and south")
	put(d, f + Vector2i(0, -2), Walls.KIND_STONE)
	check_eq(BuildView.floor_mask(d, f), 1 | 2 | 4, "a wall's face to the north")
	var seen: Dictionary[Rect2i, bool] = {}
	for y: int in 4:
		for x: int in 4:
			var src2: Rect2i = BuildView.floor_rect(d, Vector2i(40 + x, 40 + y))
			check(bounds.encloses(src2) and sheet.get_region(src2).get_used_rect().size == Vector2i(16, 16), "floor piece %s is on the sheet" % src2)
			seen[src2] = true
	check_eq(seen.size(), 16, "4 x 4 floor pieces before the paving repeats")
	for piece: StringName in [Building.STONE_WALL, Building.DOOR, Building.STONE_FLOOR, Building.LANTERN]:
		var image: Image = BuildGhost.piece_image(piece)
		if piece == Building.LANTERN:
			check(image.get_data() == LightGen.to_rgba8(FixtureView.FABLE_POST.get_image()).get_data(), "the lantern's ghost is the post")
			continue
		# written out: the lone top or floor piece at x 0, the lone face (a door's: the shut one) under a wall's or a door's top
		var top: Rect2i = Rect2i(0, BuildView.FLOORS_Y if piece == Building.STONE_FLOOR else 0, 16, 16)
		var same: bool = image.get_region(Rect2i(0, 0, 16, 16)).get_data() == sheet.get_region(top).get_data()
		if piece != Building.STONE_FLOOR:
			var face: Rect2i = Rect2i(0, BuildView.DOORS_Y if piece == Building.DOOR else BuildView.FABLE_FACES_Y, 16, 24)
			same = same and image.get_region(Rect2i(0, 16, 16, 24)).get_data() == sheet.get_region(face).get_data()
		check(same and image.get_size() == Vector2i(16, 16 if piece == Building.STONE_FLOOR else 40), "%s's ghost is the piece alone" % piece)


# --- main.tscn -----------------------------------------------------------------------------------------------

func _click(main: Main, p: Player, target: Vector2i) -> void:
	p.begin_tick()
	p.tick_controls(Vector2i.ZERO, Vector2(target * Config.TILE) + Vector2(8, 8), true, true, true, TICK)
	main.step_combat(TICK)


func _aim(main: Main, p: Player, target: Vector2i) -> void:
	p.begin_tick()
	p.tick_controls(Vector2i.ZERO, Vector2(target * Config.TILE) + Vector2(8, 8), true, false, false, TICK)
	main._show_build_ghost()


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	var p: Player = main.player
	if not check(p != null, "main has an offline player"):
		return
	p.local_input = false
	main.arenas[Config.MAP_SURFACE].spawning = false
	var data: WorldData = main.world.data
	p.inventory.clear()
	p.inventory.add(&"stone_wall", 6)
	p.inventory.add(&"door", 1)
	p.inventory.add(&"lantern", 1)
	p.inventory.add(&"stone_floor", 4)
	p.inventory.select(0)
	p.teleport(on(Vector2i(65, 52)))
	# The ghost: gold on open ground, red where it may not go (a stone there; the face on my own feet).
	_aim(main, p, Vector2i(66, 51))
	check(main.build_ghost.visible and main.build_ghost.allowed and main.build_ghost.piece == &"stone_wall"
		and main.build_ghost.position == Vector2(66 * 16, 51 * 16), "the ghost: the wall, allowed, on the aimed tile")
	p.begin_tick()
	p.tick_controls(Vector2i.ZERO, Vector2(Vector2i(66, 51) * Config.TILE) + Vector2(8, 8), false, false, false, TICK)
	main._show_build_ghost()
	check(not p.aim_active and main.build_ghost.visible, "the mouse lies still: the ghost stays while the wall is in the hand")
	p.inventory.select(7)
	main._show_build_ghost()
	check(not main.build_ghost.visible, "nothing in the hand: no ghost")
	p.inventory.select(0)
	# M7-fix: bodies move without a world edit: the ghost judges again every GHOST_RECHECK_TICKS (a heretic onto the face).
	var ha: Arena = main.arenas[Config.MAP_SURFACE]
	var hh: HereticSim = ha.spawn_heretic(on(Vector2i(66, 52)))
	var turned: int = -1
	for i: int in Main.GHOST_RECHECK_TICKS + 1:
		_aim(main, p, Vector2i(66, 51))
		if turned < 0 and not main.build_ghost.allowed:
			turned = i
	check(turned >= 0 and turned <= Main.GHOST_RECHECK_TICKS, "a heretic stepped onto its face: red within %d ticks (%d)" % [
		Main.GHOST_RECHECK_TICKS, turned])
	ha.heretics.erase(hh)
	for i2: int in Main.GHOST_RECHECK_TICKS + 1:
		_aim(main, p, Vector2i(66, 51))
	check(main.build_ghost.allowed, "gone again: gold")
	# M7-fix: the ghost's cost next to the spawn slots, the aim moving every tick (M7b: about 13 ms a tick).
	p.teleport(on(Vector2i(63, 52)))
	var t0: int = Time.get_ticks_usec()
	for i3: int in 60:
		_aim(main, p, Vector2i(62, 53) if i3 % 2 == 0 else Vector2i(64, 53))
	var per: float = (Time.get_ticks_usec() - t0) / 60.0 / 1000.0
	note("build ghost next to the spawn slots, the aim moving every tick: %.3f ms a tick" % per)
	check(per < 3.0, "the build ghost next to the spawn slots costs under 3 ms a tick (%.3f ms)" % per)
	p.teleport(on(Vector2i(65, 52)))
	data.set_value(WorldData.Layer.VEGETATION, Vector2i(66, 51), WorldItems.value_of(&"stone_a"))
	main.world.revision += 1
	_aim(main, p, Vector2i(66, 51))
	check(main.build_ghost.visible and not main.build_ghost.allowed, "on a stone: red")
	data.set_value(WorldData.Layer.VEGETATION, Vector2i(66, 51), 0)
	main.world.revision += 1
	_aim(main, p, Vector2i(65, 51))
	check(main.build_ghost.visible and not main.build_ghost.allowed, "right north: its face on my feet, red")
	# A click builds (one piece in the light).
	_click(main, p, Vector2i(66, 51))
	check_eq(Walls.kind_at(data, Vector2i(66, 51)), Walls.KIND_STONE, "a click put the wall down")
	check_eq(p.inventory.count_of(&"stone_wall"), 5, "one piece used (in the light)")
	check_eq(main.world.builds.verify()["built"], 1, "drawn")
	# playtest (craft-12): the wall just built is not hidden under the red ghost while the aim stays on it; aimed away the ghost is back.
	_aim(main, p, Vector2i(66, 51))
	check(not main.build_ghost.visible, "aimed at the wall just built with a wall in hand: no ghost over it")
	_aim(main, p, Vector2i(64, 51))
	check(main.build_ghost.visible, "aimed at the next tile: the ghost again")
	p.teleport(on(Vector2i(65, 52)))
	_aim(main, p, Vector2i(66, 52))
	check(Walls.is_face(data, Vector2i(66, 52)) and main.build_ghost.visible, "aimed at the tile below that wall: the ghost of the next one south")
	p.teleport(on(Vector2i(65, 51)))
	# The door east of it: F opens and closes it.
	p.inventory.select(1)
	p.teleport(on(Vector2i(68, 52)))
	_click(main, p, Vector2i(67, 51))
	check_eq(Walls.kind_at(data, Vector2i(67, 51)), Walls.KIND_DOOR, "the door down")
	p.teleport(on(Vector2i(68, 53)))
	p.aim_sector = Aim.sector(Vector2(67 * 16 + 8, 52 * 16 + 8) - p.sim_position, p.aim_sector)
	p.aim_cell = Aim.target_cell(p.sim_position, p.aim_sector)
	check_eq(p.aim_cell, Vector2i(67, 52), "aimed at the door's face")
	main.pick_up()
	check_eq(Walls.kind_at(data, Vector2i(67, 51)), Walls.KIND_DOOR_OPEN, "F opened it")
	main.pick_up()
	check_eq(Walls.kind_at(data, Vector2i(67, 51)), Walls.KIND_DOOR, "F again closed it")
	# Right-click takes the wall down (a piece back).
	p.teleport(on(Vector2i(65, 51)))
	p.aim_sector = Aim.sector(Vector2(66 * 16 + 8, 51 * 16 + 8) - p.sim_position, p.aim_sector)
	p.aim_cell = Aim.target_cell(p.sim_position, p.aim_sector)
	var right: InputEventMouseButton = InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	main._unhandled_input(right)
	check_eq(Walls.kind_at(data, Vector2i(66, 51)), Walls.KIND_NONE, "right-click took the wall down")
	check_eq(p.inventory.count_of(&"stone_wall"), 6, "and gave the piece back")
	# M7-rf: a floor piece, then a wall on it (two clicks); right-click takes the wall down, the floor piece stays; again: the
	# floor piece up.
	p.inventory.select(3)
	p.teleport(on(Vector2i(65, 52)))
	_click(main, p, Vector2i(66, 51))
	check(data.has_floor_piece(Vector2i(66, 51)) and p.inventory.count_of(&"stone_floor") == 3, "a click laid the floor piece")
	p.inventory.select(0)
	_aim(main, p, Vector2i(66, 51))
	check(main.build_ghost.visible and main.build_ghost.allowed, "the wall's ghost over the floor piece: gold")
	_click(main, p, Vector2i(66, 51))
	check(Walls.kind_at(data, Vector2i(66, 51)) == Walls.KIND_STONE and data.has_floor_piece(Vector2i(66, 51))
		and p.inventory.count_of(&"stone_wall") == 5, "a click put the wall on it (one piece in the light)")
	p.inventory.select(3)
	_aim(main, p, Vector2i(66, 51))
	check(main.build_ghost.visible and not main.build_ghost.allowed, "a floor piece's ghost on the wall: red (lay the floor first)")
	p.teleport(on(Vector2i(65, 51)))
	p.aim_sector = Aim.sector(Vector2(66 * 16 + 8, 51 * 16 + 8) - p.sim_position, p.aim_sector)
	p.aim_cell = Aim.target_cell(p.sim_position, p.aim_sector)
	main.demolish()
	check(Walls.kind_at(data, Vector2i(66, 51)) == Walls.KIND_NONE and data.has_floor_piece(Vector2i(66, 51))
		and p.inventory.count_of(&"stone_wall") == 6, "right-click: the wall first, the floor piece stays")
	main.demolish()
	check(not data.has_floor_piece(Vector2i(66, 51)) and p.inventory.count_of(&"stone_floor") == 4, "again: the floor piece up")
	check_eq(main.world.builds.verify()["mismatches"], 0, "drawn = data throughout")
	# A lantern post with its light; the ghost hides when no piece is selected.
	p.inventory.select(2)
	p.teleport(on(Vector2i(65, 52)))
	_click(main, p, Vector2i(66, 51))
	check(data.get_value(WorldData.Layer.PLACEABLE, Vector2i(66, 51)) == WorldData.PLACEABLE_LANTERN
		and main.world.fixtures.light_nodes.has(Vector2i(66, 51)), "the lantern post down, lit")
	p.inventory.add(&"sword", 1)
	p.inventory.select(4)
	_aim(main, p, Vector2i(66, 53))
	check(not main.build_ghost.visible, "a sword selected: no ghost")
	_check_station_ghost(main, p, data)
	# The dungeon: the ghost goes with the map.
	main.travel(Config.MAP_DUNGEON)
	check(main.build_ghost.get_parent() == main.worlds[Config.MAP_DUNGEON], "the ghost moved to the dungeon")
	main.travel(Config.MAP_SURFACE)


## playtest (craft-2): a station's ghost shows where a click puts it (aimed east of the feet: beside them, away from them, WorldItems.
## place_rect_from), gold or red as the click is taken or refused, the refused tile marked; the click then puts it there.
func _check_station_ghost(main: Main, p: Player, data: WorldData) -> void:
	p.inventory.add(&"workbench", 1)
	var slot: int = -1
	for i: int in p.inventory.hotbar_size:
		if p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == &"workbench":
			slot = i
	p.inventory.select(slot)
	var spot: Vector2i = Walls.NO_CELL
	for y: int in range(56, 72):
		for x: int in range(70, 90):
			var c: Vector2i = Vector2i(x, y)
			if spot == Walls.NO_CELL and Movement.can_stand(data, on(c - Vector2i(1, 0))) \
					and WorldItems.place_refusal(data, on(c - Vector2i(1, 0)), WorldData.PLACEABLE_WORKBENCH, c, main._other_bodies()).is_empty():
				spot = c
	if not check(spot != Walls.NO_CELL, "an open spot for the workbench east of the start village"):
		return
	p.teleport(on(spot - Vector2i(1, 0)))
	var want: Rect2i = Rect2i(spot, Config.WORKBENCH_FOOTPRINT)
	_aim(main, p, spot)
	check(main.build_ghost.visible and main.build_ghost.placeable == WorldData.PLACEABLE_WORKBENCH and main.build_ghost.rect == want
		and main.build_ghost.allowed and main.build_ghost.bad.is_empty(), "the workbench's ghost: beside the feet, away from them, gold (%s)" % [
		main.build_ghost.rect])
	var far: Vector2i = want.end - Vector2i.ONE
	data.set_value(WorldData.Layer.VEGETATION, far, WorldItems.value_of(&"stone_a"))
	main.world.revision += 1
	_aim(main, p, spot)
	check(main.build_ghost.visible and not main.build_ghost.allowed and main.build_ghost.bad == ([far] as Array[Vector2i]),
		"a stone under its far end: red, that tile marked (%s)" % [main.build_ghost.bad])
	_click(main, p, spot)
	check(data.footprints(WorldData.PLACEABLE_WORKBENCH).is_empty() and p.inventory.count_of(&"workbench") == 1, "the click is refused too")
	data.set_value(WorldData.Layer.VEGETATION, far, 0)
	main.world.revision += 1
	_aim(main, p, spot)
	check(main.build_ghost.visible and main.build_ghost.allowed, "the stone gone: gold again")
	_click(main, p, spot)
	check(data.footprints(WorldData.PLACEABLE_WORKBENCH).has(want) and p.inventory.count_of(&"workbench") == 0,
		"the click puts it where the ghost showed (%s)" % [data.footprints(WorldData.PLACEABLE_WORKBENCH)])
	# playtest2 base-7: a piece's ghost on the tile just above the station: its outline is drawn above the entities (the station's picture hid
	# the whole ghost), the filled ghost stays under them.
	var g: BuildGhost = main.build_ghost
	var line: Node2D = g.get_node_or_null(^"Outline") as Node2D
	check(line != null and line.z_index >= 1 and line.z_as_relative and line.use_parent_material,
		"the ghost's outline: a child above the entities, unshaded like the ghost")
	if line != null:
		g.show_at(Building.STONE_FLOOR, want.position + Vector2i(0, -1), false)
		check(line.visible and line.is_visible_in_tree() and g.outline_points().size() == BuildGhost.outline_pixels(Building.STONE_FLOOR).size(),
			"a floor piece's ghost: its outline drawn there")
		g.show_station(WorldData.PLACEABLE_ANVIL, Rect2i(want.position + Vector2i(0, -2), Vector2i(2, 1)), true, [] as Array[Vector2i])
		check_eq(g.outline_points().size(), AltarGhost.outline_pixels(Rect2i(0, 0, 2, 1)).size(), "a station's ghost: its footprint's outline")
		g.hide_ghost()


# --- a session --------------------------------------------------------------------------------------------

func _check_session() -> void:
	var world: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	world.auto_generate = false
	world.free_camera = false
	add_node(world)
	world.generate(Config.DEFAULT_SEED)
	var s: NetSession = NetSession.new()
	s.name = &"BuildingTestNet"
	add_node(s)
	s.world = world
	s.options = CliOptions.new()
	s.role = NetSession.Role.HOST
	var host: SessionHost = SessionHostScript.new(s)
	s.host = host
	var m: NetMember = s.add_member(2, 7, "miner", on(Vector2i(66, 50)), RigData.Dir.SOUTH)
	m.gate = InputGate.new()
	var seq: int = 1
	# M7c (changed on purpose: M7b's host refused every piece): the host builds each piece with the offline rules (one
	# edit each, cost 1 in the light), opens and closes the door (DOOR) and takes the wall down (DEMOLISH).
	var at: Dictionary[StringName, Vector2i] = {&"stone_wall": Vector2i(65, 51), &"door": Vector2i(67, 51),
		&"stone_floor": Vector2i(66, 51), &"lantern": Vector2i(67, 49)}
	for id: StringName in Building.PIECES:
		m.player.inventory.clear()
		m.player.inventory.add(id, 3)
		var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(seq, Vector2i.ZERO)
		seq += 1
		f.op = NetProtocol.Op.USE
		f.slot = 0
		f.cell = at[id]
		f.map = Config.MAP_SURFACE
		m.player.begin_tick()
		host.run_frame(m, f)
		check_eq(m.player.inventory.count_of(id), 2, "%s: built for 1 in the light (refusals %s)" % [id, m.ops_refused])
		for t: int in Config.NET_OP_INTERVAL_TICKS:
			m.refill_ops()
	check_eq(s.log_for(Config.MAP_SURFACE).size(), 4, "one edit each on the host's map")
	check(Walls.kind_at(world.data, Vector2i(65, 51)) == Walls.KIND_STONE and Walls.is_door(world.data, Vector2i(67, 51))
		and world.data.has_floor_piece(Vector2i(66, 51))
		and world.data.get_value(WorldData.Layer.PLACEABLE, Vector2i(67, 49)) == WorldData.PLACEABLE_LANTERN,
		"the wall, the closed door, the floor and the lantern stand")
	for op: Array in [[NetProtocol.Op.DOOR, Vector2i(67, 51)], [NetProtocol.Op.DOOR, Vector2i(67, 51)],
			[NetProtocol.Op.DEMOLISH, Vector2i(65, 51)]]:
		var g: NetProtocol.InputFrame = NetProtocol.InputFrame.new(seq, Vector2i.ZERO)
		seq += 1
		g.op = op[0]
		g.cell = op[1]
		g.map = Config.MAP_SURFACE
		g.piece = Building.top_code(world.data, g.cell)  # M7-rf review: a DEMOLISH names the piece seen on top (DOOR: unused)
		m.player.begin_tick()
		host.run_frame(m, g)
		for t: int in Config.NET_OP_INTERVAL_TICKS:
			m.refill_ops()
	check(Walls.is_door(world.data, Vector2i(67, 51)) and not Walls.is_open_door(world.data, Vector2i(67, 51)),
		"F on the door opened it, F again closed it (two DOOR requests)")
	check_eq(Walls.kind_at(world.data, Vector2i(65, 51)), Walls.KIND_NONE, "right-click on the wall took it down")
	check_eq(m.player.inventory.count_of(&"stone_wall"), Config.BUILD_REFUND, "one wall back")
	check_eq(s.log_for(Config.MAP_SURFACE).size(), 7, "three more edits")
	check(m.ops_refused.is_empty(), "nothing refused (%s)" % m.ops_refused)


## The same building twice: the same edits and world hash.
func _check_determinism() -> void:
	var hashes: PackedStringArray = []
	for run_i: int in 2:
		var d: WorldData = _seed_world()
		var inv: Inventory = inv_with([[&"stone_wall", 20], [&"door", 2], [&"stone_floor", 8], [&"lantern", 2]])
		var steps: Array[Array] = [[Vector2i(66, 52), 0, Vector2i(66, 51)], [Vector2i(67, 52), 0, Vector2i(67, 51)],
			[Vector2i(68, 52), 1, Vector2i(68, 51)], [Vector2i(69, 53), 2, Vector2i(69, 52)], [Vector2i(70, 53), 3, Vector2i(70, 52)]]
		var out: PackedStringArray = []
		for st: Array in steps:
			var at: Vector2i = st[0]
			var slot: int = st[1]
			var target: Vector2i = st[2]
			var o: WorldItems.Outcome = Building.build(d, on(at), inv, slot, target)
			apply(d, o.edits)
			out.append("%s:%s" % [o.why, inv.describe()])
		out.append(d.content_hash())
		hashes.append("|".join(out))
	check_eq(hashes[0], hashes[1], "the same building twice: the same steps and world hash")
