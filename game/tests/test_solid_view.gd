extends "res://tests/base_test.gd"
## R93, R96: the solids of the surface: the layout's models, the list the 3D view draws from (SolidStage), the altar with its fires, the trees and
## the grass of the whole surface; the front village's altar stays a picture, and a dungeon has none of it.


func run() -> Array[String]:
	_check_stage()
	if check(SolidArt.has(&"inn") and SolidArt.has(&"altar_0"), "the oak village's solids are there (art/oak_village/layout.json)"):
		for i: int in SolidArt.TREES:
			check(SolidArt.has(StringName("tree_%d" % i)), "tree_%d" % i)
		check(SolidArt.has(&"stump"), "stump")
		await _check_world()
		await _check_flat_worlds()
	return failures


func _check_stage() -> void:
	var stage: SolidStage = SolidStage.new()
	var foot: Vector2 = Vector2(400.0, 300.0)
	var e: SolidStage.Seen = stage.make(&"inn", foot, 6.0, Vector2(100.0, 0.0))
	check(e.sprite.position == Vector2(300.0, 306.0) and e.sprite.texture == null, "its sprite stands on the foot, `sort` lower, and draws nothing")
	var rev: int = stage.revision
	var p: SolidStage.Seen = stage.make_point(foot)
	check(stage.all().size() == 2 and stage.all().has(e) and stage.all().has(p) and stage.revision > rev, "what comes is listed")
	stage.push(e, 1.0)
	stage.push(e, -1.0)
	check(stage.pushed.size() == 1 and stage.pushed.has(e) and e.push == -1.0, "pushed: once in the list")
	stage.drop(e)
	check(stage.all().size() == 1 and stage.all().has(p) and stage.pushed.is_empty(), "what goes is gone from both")
	e.sprite.free()


func _check_world() -> void:
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	add_node(w)
	await await_frames(1)
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE, Village.Kind.OAK)
	w.load_data(d)
	_check_altar(w)
	_check_trees(w)
	_check_grass(w)
	var count: int = w.solids._seen.size()
	w.load_data(d)
	check(w.solids._seen.size() == count, "the same world again: %d solids, not %d" % [count, w.solids._seen.size()])


func _check_altar(w: GameWorld) -> void:
	var a: Altar = w.altar
	var foot: Vector2 = Vector2(a.footprint_px.position.x + a.footprint_px.size.x / 2.0, a.footprint_px.end.y)
	check(a.seen != null and a.seen.spec.key == &"altar_0" and a.position == foot and a.fires.size() == 9, "the altar is a solid with nine lamps' fires")
	a.set_tier(2)
	check(a.seen.spec.key == &"altar_2" and a.fires.size() == 13 and w.solids._seen.has(a.seen), "tier 2: its own, with four candles")
	a.show_lamps(PackedInt32Array([Altar.Look.LIT, Altar.Look.UNLIT, Altar.Look.EMBER, Altar.Look.SOOT, Altar.Look.GUTTER, 0, 1, 1, 1]))
	var lit: Array[bool] = []
	for f: SolidStage.Seen in a.fires:
		lit.append(f.sprite.visible)
	check_eq(lit, [true, false, false, false, false, true, false, false, false, true, true, true, true] as Array[bool], "only the lit lamps burn, and the candles")
	a.show_lamps(PackedInt32Array())
	check(a.fires.all(func(f: SolidStage.Seen) -> bool: return f.sprite.visible), "after the prayer all burn")
	var n: int = w.solids._seen.size()
	a.set_tier(0)
	check_eq(w.solids._seen.size(), n - 4, "back at tier 0: the candles' fires are gone")


func _check_trees(w: GameWorld) -> void:
	var d: WorldData = w.data
	var seen: Dictionary[StringName, int] = {}
	var wrong: int = 0
	for i: int in d.size.x * d.size.y:
		var c: Vector2i = Vector2i(i % d.size.x, i / d.size.x)
		if d.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_TREE:
			continue
		var key: StringName = SolidArt.tree_key(c, d.size)
		seen[key] = seen.get(key, 0) + 1
		var n: Node2D = w.fixtures.nodes[c]
		var sp: Sprite2D = n.get_node(^"Sprite") as Sprite2D
		if w.fixtures._turning[c].sprite != sp or w.fixtures._turning[c].spec.key != key or n.position.y + sp.position.y != (c.y + 1) * Config.TILE:
			wrong += 1
	var total: int = seen.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
	check(wrong == 0 and total > 20 and seen.size() >= 8, "every tree of the surface is a solid on its tile's lower edge: %s (%d wrong)" % [seen, wrong])
	var o: Vector2i = Village.origin_of(d)
	check_eq(SolidArt.tree_key(o + Vector2i(3, 2), d.size), StringName("tree_%d" % ((3 * 7 + 2 * 13) % 10)), "in the village the tree its painted ground was made for")
	# felled: its stump, and the turning thing goes with the tree
	var tree: Vector2i = Walls.NO_CELL
	for c: Vector2i in w.fixtures.nodes:
		if d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_TREE:
			tree = c
			break
	var count: int = w.solids._seen.size()
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, tree, WorldData.PLACEABLE_STUMP))
	check(w.fixtures._turning[tree].spec.key == &"stump" and w.solids._seen.size() == count, "felled: a stump, a solid too")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, tree, WorldData.PLACEABLE_NONE))
	check_eq(w.solids._seen.size(), count - 1, "gone: nothing of it is turned any more")


## Plain grass and plain ash are each the one big picture by world px all over the map; where they or soil meet, the sets' own edges.
func _check_grass(w: GameWorld) -> void:
	var d: WorldData = w.data
	var plain: int = 0
	var wrong: int = 0
	var macro: Dictionary[Vector2i, bool] = {}
	for y: int in range(1, d.size.y - 1, 2):
		for x: int in range(1, d.size.x - 1, 2):
			var c: Vector2i = Vector2i(x, y)
			var drawn: Vector3i = w.ground.drawn_at(c)
			var all: bool = true
			var ash: bool = true
			for corner: int in w.ground.drawn_corners(c):
				all = all and corner == Terrain.GRASS
				ash = ash and corner == Terrain.ASH
			if ash != (drawn.x == TilesetBuilder.SRC_ASH_MACRO):
				wrong += 1
			var is_macro: bool = drawn.x == TilesetBuilder.SRC_GRASS_MACRO
			if all != is_macro or is_macro and Vector2i(drawn.y, drawn.z) != Vector2i(x % TilesetBuilder.MACRO_TILES, y % TilesetBuilder.MACRO_TILES):
				wrong += 1
			elif all:
				plain += 1
				macro[Vector2i(drawn.y, drawn.z)] = true
	check(wrong == 0 and plain > 1000 and macro.size() > 200, "%d plain grass cells from %d places of the picture (%d wrong)" % [plain, macro.size(), wrong])


## The front village keeps its flat altar; a world without a village has the solid one; the dungeon has nothing that turns.
func _check_flat_worlds() -> void:
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	add_node(w)
	await await_frames(1)
	w.load_data(SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE, Village.Kind.FRONT))
	check(w.altar.seen == null and w.altar.sprite.texture == Altar.LIT, "the front village's altar as it was")
	w.load_data(SurfaceGen.generate(Config.DEFAULT_SEED))
	check(w.altar.seen != null, "no village: the solid altar")
	w.free()
	var cave: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	add_node(cave)
	await await_frames(1)
	cave.load_data(DungeonGen.generate(Config.DEFAULT_SEED))
	check(cave.solids._seen.is_empty() and cave.village_floor.get_child_count() == 0, "the dungeon: nothing turns")
