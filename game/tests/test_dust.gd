extends "res://tests/base_test.gd"
## R89 (docs/loop.md B): the element dusts (items/dust.gd). Ice: the stream alone, walked on, the village still there, back when its time is up but
## never under anyone on the same ice; fire: trees alone (not a village piece, a building, a crop, a stump or the altar), nothing can be put on
## the burnt ground, back likewise; the ore the earth dust shows; none of it saved; the same through a guest's USE at a host; what is drawn.
## The ice dust on the third dungeon's lava, and on ground that burns.

const PM := preload("res://tests/test_prayer_main.gd")
const SessionHostScript := preload("res://net/session_host.gd")
const NetCombatTest := preload("res://tests/test_net_combat.gd")


func run() -> Array[String]:
	Village.new_kind = Village.Kind.FRONT  # a world with the start village (R92: the front one): its stream and bridge
	_check_tables()
	var w: GameWorld = _surface()
	_check_ice(w)
	_check_fire(w)
	_check_not_saved(w)
	_check_sense()
	_check_told()
	_check_behind(w)
	_check_altar(w)
	_check_lava()
	_check_douse()
	_check_session()
	_check_guest_senses()
	await _check_main()
	Village.new_kind = Village.Kind.NONE
	return failures


func _surface() -> GameWorld:
	var world: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	world.auto_generate = false
	world.free_camera = false
	add_node(world)
	world.generate(Config.DEFAULT_SEED)
	return world


static func at(d: WorldData, c: Vector2i) -> int:
	return d.get_value(WorldData.Layer.PLACEABLE, c)


static func put(d: WorldData, c: Vector2i, value: int, layer: WorldData.Layer = WorldData.Layer.PLACEABLE) -> void:
	EditLog.apply_to_data(d, EditLog.WorldEdit.new(layer, c, value))


static func apply(w: GameWorld, edits: Array[EditLog.WorldEdit]) -> void:
	for e: EditLog.WorldEdit in edits:
		w.apply_edit(e)


static func nobody() -> Array[Vector2]:
	return []


## A stretch of the stream two tiles wide with ground to stand on west of it: the bank tile.
static func bank(d: WorldData) -> Vector2i:
	for y: int in range(2, d.size.y - 2):
		for x: int in range(2, d.size.x - 4):
			var c: Vector2i = Vector2i(x, y)
			if at(d, c + Vector2i(1, 0)) == WorldData.PLACEABLE_VILLAGE_WATER and at(d, c + Vector2i(2, 0)) == WorldData.PLACEABLE_VILLAGE_WATER \
					and Movement.can_stand(d, Arena.spawn_feet(c)) and Movement.can_stand(d, Arena.spawn_feet(c + Vector2i(3, 0))):
				return c
	return Vector2i(-1, -1)


## A tree with grass south of it, its neighbours otherwise free of placeables.
static func lone_tree(d: WorldData) -> Vector2i:
	for c: Vector2i in Forest.tree_cells(d):
		var free: bool = Rect2i(3, 3, d.size.x - 6, d.size.y - 6).has_point(c)
		for y: int in range(c.y - 1, c.y + 3):
			for x: int in range(c.x - 1, c.x + 2):
				free = free and (Vector2i(x, y) == c or (at(d, Vector2i(x, y)) == 0 and d.terrain_at(Vector2i(x, y)) == Terrain.GRASS
					and d.get_value(WorldData.Layer.VEGETATION, Vector2i(x, y)) == 0))
		if free:
			return c
	return Vector2i(-1, -1)


func _check_tables() -> void:
	check_eq(ItemDB.ids().slice(113, 116), Dust.ALL, "the dusts keep their numbers, 113 to 115 (the files and the wire hold them)")
	check(ItemDB.count() <= NetProtocol.ITEMS_MAX, "and the table fits its byte (%d of %d)" % [ItemDB.count(), NetProtocol.ITEMS_MAX])
	for id: StringName in Dust.ALL:
		var r: Crafting.Recipe = Crafting.recipe(id)
		check(r != null and r.station == Crafting.CIRCLE and r.allows("cleric") and r.out_count == 2, "%s: anyone's at the circle" % id)
		var d: ItemDB.ItemDef = ItemDB.get_def(id)
		check(d.kind == ItemDB.Kind.CONSUMABLE and d.stack_max == Config.STACK_DUST and d.action == -1 and ItemIcons.texture_for(id) != null, "%s: a consumable" % id)
		check(NamesKo.ITEMS.has(id) and not NamesKo.item_does(id).contains("{"), "%s: %s" % [id, NamesKo.item_does(id)])


func _check_ice(w: GameWorld) -> void:
	var d: WorldData = w.data
	var before: String = d.content_hash()
	var b: Vector2i = bank(d)
	if not check(b.x > 0, "a bank of the stream"):
		return
	var feet: Vector2 = Arena.spawn_feet(b)
	var inv: Inventory = Inventory.new()
	inv.add(Dust.ICE, 3)
	var dust: Dust = Dust.new(d)
	check_eq(Dust.refusal(d, feet, Dust.ICE, b + Vector2i(2, 0)), WorldItems.WHY_REACH, "two tiles off: too far")
	check_eq(Dust.refusal(d, feet, Dust.FIRE, b + Vector2i(1, 0)), Dust.WHY_NO_TREE, "water does not burn")
	var r: Dust.Result = dust.use(feet, inv, 0, Dust.ICE, b + Vector2i(1, 0))
	check(r.ok() and inv.count_of(Dust.ICE) == 2 and r.cells.size() >= 6, "frozen across for one dust: %d tiles" % r.cells.size())
	apply(w, r.edits)
	var row: bool = true
	for x: int in range(0, 4):
		row = row and Movement.can_stand(d, Arena.spawn_feet(b + Vector2i(x, 0)))
	check(row, "a person walks from bank to bank")
	check(Village.present(d), "the village is still the village")
	var anchor: Vector2i = Village.origin_of(d) + Village.layout(Village.Kind.FRONT).anchor
	var anchor_was: int = at(d, anchor)
	put(d, anchor, WorldData.PLACEABLE_ICE)
	check(Village.present(d), "with its own mark frozen too")
	put(d, anchor, anchor_was)
	check_eq(WorldItems.place_refusal(d, feet, WorldData.PLACEABLE_TORCH, b + Vector2i(1, 0)).is_empty(), false, "nothing is put down on it")
	check(w.fixtures.verify()["mismatches"] == 0 and w.dust_view.plates.size() == r.cells.size(), "drawn, a plate a tile")
	var ends: int = 0
	for c: Vector2i in w.dust_view.plates:
		var open: Vector4 = (w.dust_view.plates[c].material as ShaderMaterial).get_shader_parameter(&"open")
		for i: int in 4:
			var beside: int = at(d, c + ([Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT] as Array[Vector2i])[i])
			ends += int((open[i] == 1.0) != (beside == WorldData.PLACEABLE_VILLAGE_WATER))
	check_eq(ends, 0, "broken off where the water goes on, whichever tile froze last")
	# Someone on the far tile of the ice when the time is up: none of the patch goes.
	var on_ice: Array[Vector2] = [Arena.spawn_feet(b + Vector2i(2, 0))]
	var gone: int = 0
	for i: int in Config.ICE_TICKS + 5:
		gone += dust.step(func() -> Array[Vector2]: return on_ice).size()
	check_eq(gone, 0, "nobody is left in the water")
	on_ice[0] = feet + Vector2(9, 0)  # a foot still over the edge
	check_eq(dust.step(func() -> Array[Vector2]: return on_ice).size(), 0, "nor half on it")
	var back: Array[EditLog.WorldEdit] = dust.step(nobody)
	apply(w, back)
	check(back.size() == r.cells.size() and dust.left.is_empty() and d.content_hash() == before, "off it: the stream as it was")
	check(w.dust_view.plates.is_empty(), "and nothing drawn")
	# Again before it is up: its time starts over.
	apply(w, dust.use(feet, inv, 0, Dust.ICE, b + Vector2i(1, 0)).edits)
	for i: int in Config.ICE_TICKS - 1:
		dust.step(nobody)
	check(dust.use(feet, inv, 0, Dust.ICE, b + Vector2i(1, 0)).ok(), "a second dust on the ice")
	check(dust.step(nobody).is_empty() and dust.left[b + Vector2i(1, 0)] == Config.ICE_TICKS - 1, "starts it over")
	check_eq(dust.use(feet, inv, 0, Dust.ICE, b + Vector2i(1, 0)).why, Dust.WHY_GONE, "none left in the bag")
	var taken_over: Dust = Dust.new(d)
	check_eq(taken_over.left.size(), r.cells.size(), "a world taken over with ice on it: it is timed again")
	for i: int in Config.ICE_TICKS:
		apply(w, taken_over.step(nobody))
	check_eq(d.content_hash(), before, "and goes")


func _check_fire(w: GameWorld) -> void:
	var d: WorldData = w.data
	var t: Vector2i = lone_tree(d)
	if not check(t.x > 0, "a tree in the open"):
		return
	# Round it: a wall, a door, a stump, a crop on soil, a village piece, a piece of the altar's kind, a lantern.
	put(d, t + Vector2i(-1, -1), Walls.pack(Walls.KIND_STONE, 0), WorldData.Layer.WALL)
	put(d, t + Vector2i(1, -1), Walls.pack(Walls.KIND_DOOR, 0), WorldData.Layer.WALL)
	put(d, t + Vector2i(0, -1), WorldData.PLACEABLE_STUMP)
	put(d, t + Vector2i(-1, 0), WorldData.PLACEABLE_VILLAGE)
	put(d, t + Vector2i(1, 0), WorldData.PLACEABLE_LANTERN)
	put(d, t + Vector2i(1, 1), WorldData.PLACEABLE_WORKBENCH)
	d.set_value(WorldData.Layer.VEGETATION, t + Vector2i(-1, 1), Farming.Field.new(Farming.KIND_HEALING, 1, false, false).value())
	var kept: String = d.content_hash()
	var feet: Vector2 = Arena.spawn_feet(t + Vector2i(0, 1))
	var inv: Inventory = Inventory.new()
	inv.add(Dust.FIRE, 1)
	var dust: Dust = Dust.new(d)
	var r: Dust.Result = dust.use(feet, inv, 0, Dust.FIRE, t)
	check(r.ok() and r.cells == ([t] as Array[Vector2i]) and r.edits.size() == 1, "the tree alone burns: %s" % [r.cells])
	apply(w, r.edits)
	check(at(d, t) == WorldData.PLACEABLE_BURNT and Movement.can_stand(d, Arena.spawn_feet(t)), "and one walks through")
	check_eq(inv.count_of(&"log"), 0, "no logs: they are the axe's")
	check(not WorldItems.place_refusal(d, feet, WorldData.PLACEABLE_TORCH, t).is_empty(), "nothing is put down where a tree comes back")
	inv.add(&"stone_wall", 1)
	check(not Building.build(d, feet, inv, 0, t, [] as Array[Vector2]).ok() and not Farm.new(d).till(feet, t).ok(), "nor built, nor tilled")
	check_eq(Forest.chop_refusal(d, feet, Forest.AXE, t), Forest.WHY_NO_TREE, "nor chopped")
	var there: Array[Vector2] = [Arena.spawn_feet(t)]
	for i: int in Config.BURNT_TICKS + 2:
		apply(w, dust.step(func() -> Array[Vector2]: return there))
	check_eq(at(d, t), WorldData.PLACEABLE_BURNT, "someone stands there: the tree waits")
	apply(w, dust.step(nobody))
	check_eq(d.content_hash(), kept, "then all is as it was")
	inv.add(Dust.FIRE, 1)
	check_eq(Dust.refusal(d, Arena.spawn_feet(Vector2i(62, 52)), Dust.FIRE, Vector2i(62, 51)), Dust.WHY_NO_TREE, "the village has nothing to burn")


func _check_not_saved(w: GameWorld) -> void:
	var d: WorldData = w.data
	var clean: String = d.content_hash()
	var b: Vector2i = bank(d)
	var t: Vector2i = Forest.tree_cells(d)[0]
	put(d, b + Vector2i(1, 0), WorldData.PLACEABLE_ICE)
	put(d, t, WorldData.PLACEABLE_BURNT)
	var saved: WorldSave.Saved = WorldSave.Saved.new()
	saved.world_seed = d.world_seed
	check_eq(WorldSave._read_map(WorldSave._map_bytes(d, Rect2i()), Config.MAP_SURFACE, saved, WorldSave.FORMAT_VERSION), "", "the file's map reads")
	check(saved.maps[Config.MAP_SURFACE].content_hash() == clean and saved.hashes[Config.MAP_SURFACE] == clean, "and holds the stream and the tree")
	check(at(d, t) == WorldData.PLACEABLE_BURNT, "the game's own world goes on as it is")
	var opened: WorldData = saved.maps[Config.MAP_SURFACE]
	for c: Vector2i in [b + Vector2i(1, 0), t] as Array[Vector2i]:
		var to: Vector2 = Dust.beside(opened, Arena.spawn_feet(c))
		check(Movement.can_stand(opened, to) and to.distance_to(Arena.spawn_feet(c)) < 4 * Config.TILE, "who stood on %s starts beside it" % c)
	check_eq(Dust.beside(opened, Arena.spawn_feet(b)), Arena.spawn_feet(b), "others where they were")
	check_eq(Dust.thawed(opened), opened, "nothing changed: no copy")
	d.new_drop_id()
	check_eq(Dust.thawed(d).drop_serial, d.drop_serial, "the copy counts its drops on")
	var sent: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(d))
	check(sent != null and at(sent, t) == WorldData.PLACEABLE_BURNT, "a guest who joins is sent it as it is")
	put(d, b + Vector2i(1, 0), WorldData.PLACEABLE_VILLAGE_WATER)
	put(d, t, WorldData.PLACEABLE_TREE)


func _check_sense() -> void:
	var d: WorldData = DungeonGen.generate(1)
	d.map_id = Config.MAP_DUNGEON
	var ore: Vector2i = Vector2i(-1, -1)
	for i: int in d.size.x * d.size.y:
		var c: Vector2i = Vector2i(i % d.size.x, i / d.size.x)
		if ore.x < 0 and Walls.ore_at(d, c) != Walls.ORE_NONE and Walls.is_wall(d, c):
			ore = c
	var feet: Vector2 = Arena.spawn_feet(ore + Vector2i(3, 0))
	var near: Array[Vector2i] = Dust.ores_near(d, feet)
	check(near.has(ore) and near.all(func(c: Vector2i) -> bool: return (c - ore - Vector2i(3, 0)).length() <= Config.SENSE_RADIUS_TILES), "the ore round him: %d" % near.size())
	var inv: Inventory = Inventory.new()
	inv.add(Dust.EARTH, 1)
	var hash: String = d.content_hash()
	check(Dust.new(d).use(feet, inv, 0, Dust.EARTH, ore).ok() and inv.count_of(Dust.EARTH) == 0 and d.content_hash() == hash, "one used, the world untouched")
	d.map_id = Config.MAP_SURFACE
	check_eq(Dust.refusal(d, feet, Dust.EARTH, ore), Dust.WHY_NO_ORE_HERE, "on the surface: kept")


## Which of the ore out of the picture he is told of: what he can dig, then a kind he sees none of, then the nearest.
func _check_told() -> void:
	var d: WorldData = DungeonGen.generate(1)
	d.map_id = Config.MAP_DUNGEON
	var feet: Vector2 = DungeonGen.arrival_point(d)
	var walls: Array[Vector2i] = []
	for y: int in range(-12, 13):
		for x: int in range(-12, 13):
			var c: Vector2i = Aim.feet_cell(feet) + Vector2i(x, y)
			if Walls.is_wall(d, c) and Walls.hardness(d, c) <= Config.HARDNESS_CAP_COMMON and Walls.ore_at(d, c) == Walls.ORE_NONE:
				walls.append(c)
	walls.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Dust.middle_of(a).distance_to(feet) < Dust.middle_of(b).distance_to(feet))
	if not check(walls.size() > 20, "rock about the stairs: %d" % walls.size()):
		return
	var three: Array[Vector2i] = [walls[0], walls[walls.size() / 2], walls[walls.size() - 1]]
	const CU: int = Walls.ORE_COPPER
	const FE: int = Walls.ORE_IRON
	for row: Array in [[[CU, FE, CU], [0, 1, 2], 1, 0], [[CU, FE, CU], [1, 2], 1, 2], [[CU, FE, CU], [2], 2, 2], [[FE, FE, CU], [1, 2], 2, 2], [[CU, FE, CU], [1], 1, 1],
			[[FE, FE, FE], [1, 2], 1, 1], [[CU, CU, Walls.ORE_SILVER], [0, 1, 2], 2, 2], [[CU, FE, CU], [], -1, -1]]:
		var kinds: Array = row[0]
		var out: Array = row[1]
		var away: Array[Vector2i] = []
		for i: int in 3:
			var kind: int = kinds[i]
			d.set_value(WorldData.Layer.ORE, three[i], kind)
			if out.has(i):
				away.append(three[i])
		for i: int in 2:
			var cls: String = ["miner", "paladin"][i]
			check_eq(three.find(Dust.to_tell(d, feet, cls, three, away)), row[2 + i], "ores %s, out of the picture %s: a %s is told of" % [kinds, out, cls])


## The village's bank behind the stream, which no way leads to: who crossed the ice is not shut in there.
func _check_behind(w: GameWorld) -> void:
	var d: WorldData = w.data
	var none: Dictionary[Vector2i, bool] = {}
	var from: Vector2i = Walls.NO_CELL
	for y: int in range(2, d.size.y - 2):
		for x: int in range(2, d.size.x - 5):
			var c: Vector2i = Vector2i(x, y)
			if from == Walls.NO_CELL and at(d, c + Vector2i(1, 0)) == WorldData.PLACEABLE_VILLAGE_WATER and at(d, c + Vector2i(2, 0)) == WorldData.PLACEABLE_VILLAGE_WATER \
					and Movement.can_stand(d, Arena.spawn_feet(c)) and Building.reaches(d, c, none) \
					and Movement.can_stand(d, Arena.spawn_feet(c + Vector2i(3, 0))) and not Building.reaches(d, c + Vector2i(3, 0), none):
				from = c
	if not check(from != Walls.NO_CELL, "the closed bank"):
		return
	var before: String = d.content_hash()
	var inv: Inventory = Inventory.new()
	inv.add(Dust.ICE, 1)
	var dust: Dust = Dust.new(d)
	apply(w, dust.use(Arena.spawn_feet(from), inv, 0, Dust.ICE, from + Vector2i(1, 0)).edits)
	var who: Array[Vector2] = [Arena.spawn_feet(from + Vector2i(3, 0))]
	var feet: Callable = func() -> Array[Vector2]: return who
	for i: int in Config.ICE_TICKS + 3 * Config.DUST_WAIT_TICKS:
		apply(w, dust.step(feet, feet))
	check(at(d, from + Vector2i(1, 0)) == WorldData.PLACEABLE_ICE, "over there: the ice waits for him")
	who[0] = Arena.spawn_feet(from)
	for i: int in Config.DUST_WAIT_TICKS + 1:
		apply(w, dust.step(feet, feet))
	check_eq(d.content_hash(), before, "back again: it melts")


## An altar put down beside a burnt tree: no spawn slot where the tree comes back.
func _check_altar(w: GameWorld) -> void:
	var d: WorldData = w.data
	var altar: Rect2i = d.altar_rect
	var tried: int = 0
	for t: Vector2i in Forest.tree_cells(d):
		for y: int in range(t.y - 5, t.y + 3):
			for x: int in range(t.x - 5, t.x + 3):
				var rect: Rect2i = Rect2i(Vector2i(x, y), altar.size)
				if tried >= 3 or not Rect2i(Vector2i.ZERO, d.size).grow(-3).encloses(rect) or rect.has_point(t):
					continue
				var on_slot: bool = AltarMove.slot_feet(rect, d).any(func(s: Vector2) -> bool: return Movement.feet_box(s).intersects(Rect2(t * Config.TILE, Vector2(16, 16))))
				if not on_slot or AltarMove.place_refusal(d, rect) != AltarMove.WHY_SLOTS:
					continue
				tried += 1
				put(d, t, WorldData.PLACEABLE_BURNT)
				check_eq(AltarMove.place_refusal(d, rect), AltarMove.WHY_SLOTS, "the altar at %s with a slot on burnt %s" % [rect.position, t])
				put(d, t, WorldData.PLACEABLE_TREE)
	check(tried > 0, "places with a slot on a tree tried: %d" % tried)


## A host and a guest (no sockets): the guest's click in the dungeon takes one dust and shows the ore on his own machine, once.
func _check_guest_senses() -> void:
	var helper: NetCombatTest = NetCombatTest.new()
	helper.tree = tree
	var r: NetCombatTest.Rig = helper._rig("paladin")
	var c: NetCombatTest.Client = helper._join(r, 101, "herbalist")
	var m: NetMember = NetCombatTest.hm(r, c)
	r.host.move_to_map(m, Config.MAP_DUNGEON)
	helper._tick(r, 8)
	m.player.inventory.clear()
	m.player.inventory.add(Dust.EARTH, 2)
	m.player.inventory.select(0)
	m.inventory_dirty = true
	helper._tick(r, 5)
	var shown: Array[Vector2i] = []
	c.s.local.player.action_impact.connect(func(item: StringName, _anim: int, cell: Vector2i) -> void:
		if item == Dust.EARTH:
			shown.append(cell))
	c.s.local.player.purify_on = true
	c.action = NetBot.Action.new()
	c.action.mouse = c.s.local.player.sim_position + Vector2(20, 0)
	c.action.aiming = true
	c.action.use_pressed = true
	helper._tick(r)
	c.action = null
	helper._tick(r, Purify.impact_tick() + 20)
	check_eq(m.player.inventory.count_of(Dust.EARTH), 1, "a guest's earth dust: one taken by the host")
	check_eq(shown.size(), 1, "and his own machine is told to show the ore, once")
	helper._free_rig(r)
	failures.append_array(helper.failures)
	helper.cleanup()


## The lava freezes as the stream does: walked on, the same time, back under nobody, and not saved.
func _check_lava() -> void:
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	w.map_id = Config.MAP_DUNGEON3
	w.auto_generate = false
	w.free_camera = false
	w.dungeons = DungeonSet.WIDE
	add_node(w)
	w.generate(1)
	var d: WorldData = w.data
	var before: String = d.content_hash()
	var pools: Array[Vector3] = DungeonGen.lava_pools(d)
	var c: Vector2i = Vector2i(-1, -1)  # a tile of lava with floor to stand on west of it
	for p: Vector3 in pools:
		var of: Vector2i = Aim.cell_of(Vector2(p.x, p.y))
		while WorldData.is_lava(at(d, of)):
			of.x -= 1
		if Movement.can_stand(d, Arena.spawn_feet(of)):
			c = of + Vector2i.RIGHT
			break
	if not check(c.x > 0, "a shore of the lava"):
		return
	var feet: Vector2 = Arena.spawn_feet(c + Vector2i.LEFT)
	var inv: Inventory = Inventory.new()
	inv.add(Dust.ICE, 2)
	inv.add(Dust.FIRE, 1)
	var dust: Dust = Dust.new(d)
	check_eq(Dust.refusal(d, feet, Dust.FIRE, c), Dust.WHY_NO_TREE, "fire does nothing to it")
	check(not Movement.can_stand(d, Arena.spawn_feet(c)), "nobody walks on it")
	var r: Dust.Result = dust.use(feet, inv, 0, Dust.ICE, c)
	check(r.ok() and r.cells.size() >= 3 and r.edits.all(func(e: EditLog.WorldEdit) -> bool: return e.value == WorldData.PLACEABLE_LAVA_COLD), "%d tiles of it frozen" % r.cells.size())
	apply(w, r.edits)
	check(r.cells.all(func(on: Vector2i) -> bool: return d.blocked_bits_at(on) == 0) and Movement.can_stand(d, Arena.spawn_feet(c)), "walked on, and nothing stops at it")
	check(not WorldItems.place_refusal(d, feet, WorldData.PLACEABLE_TORCH, c).is_empty(), "nothing is put down on it")
	check_eq(DungeonGen.lava_pools(d), pools, "the pools are drawn where they were")
	check(w.lava_view.cold.size() == r.cells.size() and w.dust_view.plates.is_empty() and w.fixtures.verify()["mismatches"] == 0, "the frozen part is the lava's picture")
	var flat: Flat3D = Flat3D.new()
	add_node(flat)
	var seen: Vector2i = Vector2i(DeepLook._there, DeepLook._third)
	for own: int in 2:  # with a look of its own the floor shows the lava: then only the crusts are laid
		DeepLook._there = own
		DeepLook._third = own
		var laid: Lava3D = add_node(Lava3D.new()) as Lava3D
		laid.setup(d, Ground3D.new(), w.lava_view)
		laid.follow(flat)
		check(laid.get_child_count() == pools.size() * (2 - own) and laid._crusts.size() == pools.size(), "each pool is laid once (%d)" % laid.get_child_count())
	DeepLook._there = seen.x
	DeepLook._third = seen.y
	var turned: Lava3D = add_node(Lava3D.new()) as Lava3D
	turned.setup(d, Ground3D.new(), w.lava_view)
	check(turned._crusts.size() == pools.size() and not turned._crusts.any(func(m: MeshInstance3D) -> bool: return m.visible), "in the turned look each pool has a crust to show")
	turned._show_cold()
	check(turned._crusts.filter(func(m: MeshInstance3D) -> bool: return m.visible).size() == 1 and turned._tiles.get_pixelv(c).r8 == Lava3D.COLD, "and the frozen one shows it")
	check(w.lava_view.cold.values().all(func(of: PackedVector2Array) -> bool: return of.size() >= 3), "each tile a shape")
	check_eq(Dust.thawed(d).content_hash(), before, "a file holds the lava")
	var gone: int = 0
	var on_it: Array[Vector2] = [Arena.spawn_feet(c)]
	for i: int in Config.ICE_TICKS + 5:
		gone += dust.step(func() -> Array[Vector2]: return on_it).size()
	check_eq(gone, 0, "it stays under whoever is on it")
	apply(w, dust.step(nobody))
	check(d.content_hash() == before and w.lava_view.cold.is_empty(), "then it is lava as it was")
	turned._show_cold()
	check(not turned._crusts.any(func(m: MeshInstance3D) -> bool: return m.visible) and turned._tiles.get_pixelv(c).r8 == Lava3D.HOT, "in the turned look too")
	NamesKo.lava_here = true
	check(NamesKo.item_does(Dust.ICE).contains("용암"), "down there its card says so: %s" % NamesKo.item_does(Dust.ICE))
	NamesKo.lava_here = false
	check(not NamesKo.item_does(Dust.ICE).contains("용암"), "and elsewhere it does not")


## Ground that burns goes out, whole, where the ice dust's tiles touch it.
func _check_douse() -> void:
	var d: WorldData = WorldData.new(Vector2i(32, 32))
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	var feet: Vector2 = Arena.spawn_feet(Vector2i(10, 10))
	var aim: Vector2i = Vector2i(11, 10)
	var inv: Inventory = Inventory.new()
	inv.add(Dust.ICE, 2)
	inv.add(Dust.FIRE, 1)
	var dust: Dust = Dust.new(d)
	check_eq(dust.use(feet, inv, 0, Dust.ICE, aim).why, Dust.WHY_NO_WATER, "dry ground that does not burn: nothing, and no dust is gone")
	var reach: float = HereticSim.kind_num(HereticSim.FIREBOMB, "fire_radius_px")
	var edge: float = (aim.x + 2.0) * Config.TILE
	a._lay_fire(Vector2(edge + reach - 1.0, aim.y * Config.TILE + 8.0), 4)
	a._lay_fire(Vector2(edge + reach + 1.0, aim.y * Config.TILE + 8.0), 4)
	check_eq(d.fires.size(), 2, "the map knows what burns")
	check_eq(Dust.refusal(d, feet, Dust.FIRE, aim), Dust.WHY_NO_TREE, "fire does not put out fire")
	var r: Dust.Result = dust.use(feet, inv, 0, Dust.ICE, aim)
	check(r.ok() and r.edits.is_empty() and inv.count_of(Dust.ICE) == 1, "one dust")
	check(a.douse_on(r.douses) == 1 and a.fires.size() == 1 and a.fires[0].pos.x > edge + reach and d.fires.size() == 1, "the fire it touches by a px is out, the other is not")
	check_eq(a.bursts.filter(func(b: Arena.Burst) -> bool: return b.kind == Arena.BurstKind.FIRE_OUT).size(), 1, "seen going out")
	check_eq(dust.use(feet, inv, 0, Dust.ICE, aim).why, Dust.WHY_NO_WATER, "none left in reach")
	for i: int in a.fires[0].ticks + 1:
		a.step([] as Array[Player])
	check(a.fires.is_empty() and d.fires.is_empty(), "burnt out, the map knows it too")


func _check_session() -> void:
	var world: GameWorld = _surface()
	var s: NetSession = NetSession.new()
	add_node(s)
	s.world = world
	s.options = CliOptions.new()
	s.role = NetSession.Role.HOST
	var host: SessionHost = SessionHostScript.new(s)
	s.host = host
	host.forest_of(Config.MAP_SURFACE)
	var b: Vector2i = bank(world.data)
	var m: NetMember = s.add_member(2, 7, "archer", Arena.spawn_feet(b), RigData.Dir.EAST)
	m.gate = InputGate.new()
	m.player.inventory.clear()
	m.player.inventory.add(Dust.ICE, 1)
	m.player.inventory.select(0)
	var fight: Arena = Arena.new()
	fight.setup(world.data, 1)
	host.arenas[Config.MAP_SURFACE] = fight
	fight._lay_fire(Arena.spawn_feet(b), 0)
	var log_before: int = s.log_for(Config.MAP_SURFACE).size()
	for i: int in Purify.impact_tick() + 3:
		m.refill_ops()
		var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(i + 1, Vector2i.ZERO)
		f.map = Config.MAP_SURFACE
		if i == 0:
			f.op = NetProtocol.Op.USE
			f.slot = 0
			f.cell = b + Vector2i(1, 0)
		m.player.begin_tick()
		host.run_frame(m, f)
	check(fight.fires.is_empty() and world.data.fires.is_empty(), "the fire on the bank is out, on the host")
	var ice: int = world.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_ICE)
	check(ice >= 6 and m.player.inventory.count_of(Dust.ICE) == 0, "a guest's dust freezes the host's stream (%d, %s)" % [ice, m.ops_refused])
	check_eq(s.log_for(Config.MAP_SURFACE).size() - log_before, ice, "each tile an edit everyone gets")
	m.player.teleport(Arena.spawn_feet(b + Vector2i(2, 0)))
	for i: int in Config.ICE_TICKS + 2:
		host._step_dusts()
	check_eq(world.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_ICE), ice, "the guest on it: it holds")
	m.player.teleport(Arena.spawn_feet(b))
	host._step_dusts()
	check_eq(world.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_ICE), ice, "on the bank beside it: his machine may have him on it already")
	m.player.teleport(Arena.spawn_feet(b + Vector2i(-6, 0)))
	host._step_dusts()
	check_eq(world.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_ICE), 0, "away from it: gone, for everyone")
	m.player.inventory.wear(ItemStack.new(&"armor_t1_fire", 1, 0))
	m.player.gear_on = true
	m.player._sync_view()
	var plain: Texture2D = m.player.body_light.texture
	m.player.controls = true
	m.player._sync_view()
	check(m.player.body_light.texture != plain, "the fire armour's wider light is its wearer's own, not the host's sight of a guest")
	m.player.controls = false


## What the user of the earth dust reads: of the ore out of the picture how much, and which way one lies.
func _check_said(main: Main) -> void:
	var p: Player = main.player
	var d: WorldData = p.data
	var best: Vector2 = p.sim_position
	for y: int in range(4, d.size.y - 4, 3):
		for x: int in range(4, d.size.x - 4, 3):
			var to: Vector2 = Arena.spawn_feet(Vector2i(x, y))
			if Movement.can_stand(d, to) and Dust.ores_near(d, to).size() > Dust.ores_near(d, best).size():
				best = to
	p.teleport(best)
	var ores: Array[Vector2i] = Dust.ores_near(d, best)
	var left: Array[Vector2i] = []
	for c: Vector2i in ores:
		if Dust.middle_of(c).x < best.x:
			left.append(c)
	if not check(left.size() > 0 and left.size() < ores.size(), "ore on both sides of him: %d of %d" % [left.size(), ores.size()]):
		return
	for row: Array in [[func(_at: Vector2) -> bool: return true, 0], [func(at: Vector2) -> bool: return at.x >= best.x, left.size()], [func(_at: Vector2) -> bool: return false, ores.size()]]:
		var pictured: Callable = row[0]
		var n: int = row[1]
		main.hud._note_texts.clear()
		main.sense_ore(pictured)
		var said: String = main.hud._note_texts[-1]
		var told: Vector2i = Dust.to_tell(d, best, p.class_id(), ores, left if n == left.size() else ores)
		var way: Vector2 = Dust.middle_of(told) - best
		var where: String = "%s %d칸" % [NamesKo.COMPASS[MapCam.now.side(posmod(roundi(way.angle() / (PI / 4.0)), 8))], roundi(way.length() / Config.TILE)]
		check(said.contains("광석 %d곳" % ores.size()) and said.contains("화면 밖") == (n > 0) and (n == 0 or said.ends_with(where)), "%d of %d out of the picture: %s (%s)" % [n, ores.size(), said, where])
		check(said.contains("화면 밖 %d곳" % n) == (n == left.size()), "how many: %s" % said)


func _check_main() -> void:
	var main: Main = add_node((load("res://scenes/main.tscn") as PackedScene).instantiate()) as Main
	await await_frames(2)
	main.arenas[Config.MAP_SURFACE].spawning = false
	var b: Vector2i = bank(main.world.data)
	var p: Player = PM.place(main, "cleric", b)
	p.inventory.clear()
	p.inventory.add(Dust.ICE, 1)
	p.inventory.add(Dust.EARTH, 1)
	p.inventory.select(0)
	p.purify_on = true
	main.arenas[Config.MAP_SURFACE]._lay_fire(Arena.spawn_feet(b + Vector2i(3, 0)), 1)
	p.begin_tick()
	p.tick_controls(Vector2i.ZERO, Vector2((b + Vector2i(1, 0)) * Config.TILE) + Vector2(8, 8), true, true, true, 1.0 / 60.0)
	for i: int in Purify.impact_tick() + 3:
		p.begin_tick()
		p.tick_controls(Vector2i.ZERO, Vector2((b + Vector2i(1, 0)) * Config.TILE) + Vector2(8, 8), true, false, false, 1.0 / 60.0)
		PM.step_main(main, 1)
	check(main.world.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_ICE) >= 6 and p.inventory.count_of(Dust.ICE) == 0, "a click freezes the stream")
	check(main.arenas[Config.MAP_SURFACE].stat("fires_doused") == 1 and main.world.data.fires.is_empty(), "and puts out the fire on the other bank")
	var img: Image = DustView.ice_image(main.world.data, b + Vector2i(1, 0), main.world.village.wet_at, Village.origin_of(main.world.data))
	var drawn: int = 0
	for i: int in img.get_width() * img.get_height():
		drawn += 1 if img.get_pixel(i % img.get_width(), i / img.get_width()).a > 0.0 else 0
	check(drawn > 100 and drawn < img.get_width() * img.get_height(), "the plate lies on the water, not the bank: %d px" % drawn)
	# The bridge over the stream (its row is no water): no plate beside it paints over its planks.
	var over: int = 0
	for e: Variant in Village.layout(Village.Kind.FRONT).sprites:
		var piece: Dictionary = e
		if piece.get("flat", false) != true:
			continue
		var deck: Image = (load(VillageView.ART + "props/%s.png" % str(piece["name"])) as Texture2D).get_image()
		var home: Vector2i = Village.origin_of(main.world.data)
		for wc: Vector2i in Village.layout(Village.Kind.FRONT).water:
			var at: Vector2i = wc * Config.TILE - Vector2i(DustView.BANK_PX, DustView.BANK_PX) - Vector2i(Village.num(piece["x"]), Village.num(piece["y"]))
			if not Rect2i(Vector2i.ZERO, deck.get_size()).intersects(Rect2i(at, Vector2i(Config.TILE, Config.TILE) * 2)):
				continue
			var plate: Image = main.world.dust_view._ice_texture(home + wc).get_image()
			for k: int in plate.get_width() * plate.get_height():
				var q: Vector2i = Vector2i(k % plate.get_width(), k / plate.get_width())
				if plate.get_pixelv(q).a > 0.0 and Rect2i(Vector2i.ZERO, deck.get_size()).has_point(at + q) and deck.get_pixelv(at + q).a > 0.5:
					over += 1
	check_eq(over, 0, "the ice lies under the bridge")
	# A heretic on the ice when its time is up, the player away.
	var h: HereticSim = main.arenas[Config.MAP_SURFACE].spawn_heretic(Arena.spawn_feet(b + Vector2i(2, 0)))
	for c: Vector2i in main.dust_of(main.world).left:
		main.dust_of(main.world).left[c] = 1
	for i: int in 3:
		main.step_dusts()
	check(Movement.can_stand(main.world.data, h.pos), "a heretic on it: it holds")
	h.pos = Arena.spawn_feet(b + Vector2i(-1, 0))
	main.step_dusts()
	check_eq(main.world.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_ICE), 0, "off it: water")
	main.arenas[Config.MAP_SURFACE].heretics.clear()
	if check(main.travel(Config.MAP_DUNGEON), "down"):
		p.inventory.select(1)
		for i: int in Purify.impact_tick() + 3:
			p.begin_tick()
			p.tick_controls(Vector2i.ZERO, p.sim_position + Vector2(20, 0), true, i == 0, i == 0, 1.0 / 60.0)
		check_eq(p.inventory.count_of(Dust.EARTH), 0, "a click takes the earth dust")
		check(main.current_world().dust_view.sense_left > 0, "the ore shows")
		check_eq(main.current_world().dust_view.sensed, Dust.ores_near(main.player.data, main.player.sim_position), "what is near")
		_check_said(main)
	main.get_parent().remove_child(main)
	main.free()
