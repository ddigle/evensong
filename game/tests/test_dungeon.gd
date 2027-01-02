extends "res://tests/base_test.gd"
## M3a maps and the first dungeon: the dungeon TileSet (fresh build = committed, every cliff tile with
## its corners and context), DungeonGen rules over many seeds (bedrock border, exit stairs on wall
## faces under bedrock, arrival point open next to them, the shrine spot reachable, every ore vein
## minable from where players walk, all floor connected, wall torches on faced rock, every room with a
## torch spot lit and the arrival room always (M3-fix)), determinism and
## the golden hash, the surface entrance (step 5: clear spot outside the light, gatherables as in
## M2b), the cave view (every display cell = the rule, incremental redraws = a fresh view), wall
## collision (walls and faces block, a torch does not; prediction replays the host exactly in the
## dungeon), the darkness, and travelling between maps in main.tscn (F on the entrance / exit) plus
## (M3b) a session host taking a member down and up (the full map checks are in test_net_maps.gd).

const TestWorld := preload("res://tests/test_world.gd")
const SEEDS: int = 40
const WIDE_SEEDS: int = 60


func run() -> Array[String]:
	_check_tileset()
	_check_first_dungeon()
	_check_fixtures()
	_check_cave_decor()
	_check_torch_wall_faces()
	_check_strike_batched()
	await _check_same_kind()
	_check_drawn_later()
	_check_generator_rules(DungeonSet.OLD, SEEDS)
	_check_generator_rules(DungeonSet.WIDE, WIDE_SEEDS)  # R112
	_check_determinism()
	_check_fresh()
	_check_surface_decor()
	_check_wide_set()
	_check_surface_entrance()
	_check_cave_view()
	_check_collision()
	_check_prediction_in_dungeon()
	await _check_world_scene()
	await _check_travel_in_main()
	await _check_offline_after_host_loss()
	_check_session_travel()
	return failures


# --- tileset ---------------------------------------------------------------------------------

## The first dungeon's tiles have every corner key a cave can make, so a mined cave never falls back; its own pictures over them (ores,
## cracks).
func _check_first_dungeon() -> void:
	var from: String = ProjectSettings.globalize_path("res://").path_join("../assets/concept/04-env/fable-dungeon1")
	var files: int = 0
	var off: PackedStringArray = []
	for f: String in DirAccess.get_files_at(TilesetBuilder.DUNGEON1_DIR):
		if f.ends_with(".png") or f.ends_with(".json"):
			files += 1
			if FileAccess.get_md5(TilesetBuilder.DUNGEON1_DIR + f) != FileAccess.get_md5(from.path_join(f)):
				off.append(f)
	check(files == 29 and off.is_empty(), "its %d files are byte copies of fable-dungeon1 (src/build.py --copy): %s" % [files, ", ".join(off)])
	var columns: Array[Vector2i] = [Vector2i(Walls.V_FLOOR, Walls.V_FLOOR), Vector2i(Walls.V_WALL, Walls.V_WALL), Vector2i(Walls.V_WALL, Walls.V_FACE),
		Vector2i(Walls.V_FACE, Walls.V_FLOOR), Vector2i(Walls.V_FACE, Walls.V_WALL), Vector2i(Walls.V_FLOOR, Walls.V_WALL)]
	var table: CaveTable = CaveTable.from_tile_set(load(TilesetBuilder.DUNGEON1_FABLE_PATH) as TileSet)
	var lacks: int = 0
	for west: Vector2i in columns:
		for east: Vector2i in columns:
			if not table.is_exact(CaveTable.key_of(west.x, east.x, west.y, east.y)):
				lacks += 1
	check_eq(lacks, 0, "a tile for every corner key a cave can make")
	check_eq(CaveView.tileset_path(Config.MAP_DUNGEON), TilesetBuilder.DUNGEON1_FABLE_PATH, "the first dungeon's tiles")
	var d: WorldData = DungeonGen.build(1)[0]
	d.set_value(WorldData.Layer.WALL, Walls.ore_cells(d)[0], Walls.pack(Walls.KIND_ROCK, 1))
	var view: CaveView = add_node(CaveView.new()) as CaveView
	view.setup(d)
	var v: Dictionary[String, int] = view.verify()
	check(v["missing"] + v["mismatches"] + v["overlay_mismatches"] + v["fallbacks"] == 0, "drawn as the data says, no fallback: %s" % v)
	var kinds: Dictionary[int, bool] = {}
	var looks: Dictionary[String, bool] = {}
	var mirrored: bool = true
	for c: Vector2i in view.ores:
		var ore: int = Walls.ore_at(d, c)
		kinds[ore] = CaveView.ORES[ore].has(view.ores[c].texture.resource_path) and kinds.get(ore, true)
		looks["%s|%s" % [view.ores[c].texture.resource_path, view.ores[c].flip_h]] = true
		mirrored = mirrored and view.ores[c].flip_h == CaveView.ore_flipped(c)
	var copper: bool = kinds.get(Walls.ORE_COPPER, false)
	var iron: bool = kinds.get(Walls.ORE_IRON, false)
	check(kinds.size() == 2 and copper and iron, "copper and iron from their own pictures: %s" % kinds)
	check(mirrored and looks.size() >= 12, "in four variants each, mirrored by tile (quality pass 1211: one stamp repeated): %d looks" % looks.size())
	var crack: AtlasTexture = CaveView.crack_texture(true, 2)
	check(crack.atlas == CaveView.CRACK_FACES[Config.MAP_DUNGEON]
		and CaveView.crack_texture(false, 2).atlas == CaveView.CRACK_TOPS[Config.MAP_DUNGEON], "its cracks")
	check(CaveView.crack_texture(true, 2, Config.MAP_DUNGEON2).atlas == CaveView.CRACK_FACES[Config.MAP_DUNGEON2]
		and CaveView.crack_texture(false, 2, Config.MAP_DUNGEON2).atlas == CaveView.CRACK_TOPS[Config.MAP_DUNGEON2], "the second dungeon has its own")


func _check_tileset() -> void:
	var tmp: String = "user://dungeon_rebuild_check.tres"
	for path: String in [TilesetBuilder.DUNGEON1_FABLE_PATH, TilesetBuilder.DUNGEON2_FABLE_PATH]:
		var built: TileSet = TilesetBuilder.build_cave(path)
		if not check(built != null, "%s builds from its PNGs" % path):
			return
		check_eq(ResourceSaver.save(built, tmp), OK, "%s saves" % path)
		check(FileAccess.get_file_as_string(path).length() > 1000, "committed %s is readable" % path)
		check_eq(TestWorld.normalize_ext_ids(FileAccess.get_file_as_string(tmp)).md5_text(),
			TestWorld.normalize_ext_ids(FileAccess.get_file_as_string(path)).md5_text(),
			"fresh build = committed %s (run tools/build_tileset.gd and commit)" % path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	for path: String in TilesetBuilder.DUNGEON_FILES:
		var problems: PackedStringArray = TestWorld.packed_problems(path)
		for p: String in problems:
			fail(p)
		check(problems.is_empty(), "perf [1]: %s's packed PNG = a fresh pack of its parts, imported" % path)
	var table: CaveTable = CaveView.cave_table()
	check_eq(table.exact_keys, 36, "the first dungeon's cliff set covers every corner key a cave can make (6 west x 6 east columns)")
	var second: CaveTable = CaveTable.from_tile_set(load(TilesetBuilder.DUNGEON2_FABLE_PATH) as TileSet)
	check_eq(second.exact_keys, 21, "the second dungeon's 21 of them")
	var map: Dictionary[String, int] = {"lower": Walls.V_FLOOR, "upper": Walls.V_WALL, "transition": Walls.V_FACE}
	for path: String in TilesetBuilder.DUNGEON_FILES:
		var files: Array = TilesetBuilder.DUNGEON_FILES[path]
		var json: String = files[0] + files[2]
		var infos: Array[TilesetBuilder.WangTileInfo] = TilesetBuilder.read_pixellab(json, map)
		var tiles: int = 25 + (15 if path == TilesetBuilder.DUNGEON1_FABLE_PATH else 0)  # the first one's 15 more keys
		check_eq(infos.size(), tiles, "%s: its cliff tiles" % json)
		var ts: TileSet = load(path) as TileSet
		var source: TileSetAtlasSource = ts.get_source(TilesetBuilder.SRC_ATLAS) as TileSetAtlasSource  # the cliff sheet: part 0, first column
		var ok: int = 0
		var with_context: int = 0
		for info: TilesetBuilder.WangTileInfo in infos:
			var td: TileData = source.get_tile_data(info.rect.position / Config.TILE, 0)
			if td != null and td.get_custom_data(TilesetBuilder.DATA_CORNERS) == info.corners \
					and td.get_custom_data(TilesetBuilder.DATA_CONTEXT) == info.context:
				ok += 1
			for v: int in info.context:
				if v != TilesetBuilder.CONTEXT_ANY:
					with_context += 1
					break
		check_eq(ok, tiles, "%s: every cliff tile is in the set at its box with its corners and context" % path)
		check(with_context >= 8, "%s: the JSON's pattern context was read (%d tiles have some)" % [json, with_context])
	# The two tiles of key LULU (floor west, wall east): t1_10 where the wall's top ends above, t1_4 else.
	var lulu: int = CaveTable.key_of(Walls.V_FLOOR, Walls.V_WALL, Walls.V_FLOOR, Walls.V_WALL)
	var top_end: CaveTable.Candidate = table.pick(lulu, PackedByteArray([0, 0, 1, 1]), Vector2i(3, 3))
	var plain: CaveTable.Candidate = table.pick(lulu, PackedByteArray([1, 1, 1, 1]), Vector2i(3, 3))
	check(top_end != null and plain != null and top_end.coords == Vector2i(3, 3) and plain.coords == Vector2i(3, 4),
		"context picks t1_10 at a wall's top end, t1_4 along it")
	# A key a set lacks (the second dungeon's: a face right above a wall top) is drawn with a near key.
	var gap: int = CaveTable.key_of(Walls.V_FACE, Walls.V_FACE, Walls.V_WALL, Walls.V_WALL)
	check(not second.is_exact(gap) and second.pick(gap, PackedByteArray([1, 1, 1, 1]), Vector2i.ZERO) != null,
		"a missing key falls back to a near one")


## The fixtures' canvases and bottom rows (what blocks and is hit goes by them), the shrine's fire in its bowls (its
## hues, the lower part the same in every looped frame), the torch's gold, each dungeon's own way out.
func _check_fixtures() -> void:
	var pictures: Dictionary[Texture2D, int] = {
		FixtureView.FABLE_SHRINE: FixtureView.SHRINE_BOTTOM_ROW, FixtureView.FABLE_SHRINE_BROKEN: FixtureView.SHRINE_BOTTOM_ROW,
		FixtureView.FABLE_EXITS[Config.MAP_DUNGEON]: FixtureView.ARCH_BOTTOM_ROW, FixtureView.FABLE_EXITS[Config.MAP_DUNGEON2]: FixtureView.ARCH_BOTTOM_ROW,
	}
	for tex: Texture2D in pictures:
		var used: Rect2i = LightGen.to_rgba8(tex.get_image()).get_used_rect()
		check(tex.get_size() == Vector2(48, 48) and used.end.y - 1 == pictures[tex], "%s: 48 x 48, its bottom row (%s)" % [tex.resource_path.get_file(), used])
	# Flame strip -> [its hues, how many rows at the bottom stand still]
	var strips: Dictionary[Texture2D, Array] = {FixtureView.HERETIC_FLAME_LARGE: [0.0, 30.0, 5], FixtureView.HERETIC_FLAME_SMALL: [0.0, 30.0, 3],
		FixtureView.FLAME: [30.0, 60.0, 5]}
	for tex: Texture2D in strips:
		var img: Image = LightGen.to_rgba8(tex.get_image())
		var w: int = img.get_width() / FixtureView.FLAME_FRAMES
		var still: int = strips[tex][2]
		var base: Rect2i = Rect2i(0, img.get_height() - still, w, still)
		var same: bool = w * FixtureView.FLAME_FRAMES == img.get_width()
		var moved: bool = true
		for i: int in range(1, FixtureView.FLAME_LOOP):
			same = same and img.get_region(Rect2i(base.position + Vector2i(i * w, 0), base.size)).get_data() == img.get_region(base).get_data()
			moved = moved and img.get_region(Rect2i(i * w, 0, w, base.position.y)).get_data() != img.get_region(Rect2i((i - 1) * w, 0, w, base.position.y)).get_data()
		var lo: float = strips[tex][0]
		var hi: float = strips[tex][1]
		var off: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a8 > 0 and (c.h * 360.0 < lo or c.h * 360.0 > hi):
					off += 1
		check(same and moved and off == 0, "%s: its lower %d rows still, its tongues moving, hues %d-%d (%d off)" % [tex.resource_path.get_file(), still, lo, hi, off])
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		var d: WorldData = DungeonGen.generate2(1) if map == Config.MAP_DUNGEON2 else DungeonGen.build(1)[0]
		var layers: Array[Node2D] = [add_node(Node2D.new()) as Node2D, add_node(Node2D.new()) as Node2D, add_node(Node2D.new()) as Node2D]
		var view: FixtureView = add_node(FixtureView.new()) as FixtureView
		view.setup(d, layers[0], layers[1], layers[2])
		check_eq(view.verify()["mismatches"], 0, "map %d: fixtures = data" % map)
		var out: Node2D = view.nodes[DungeonGen.exit_rect(d).position]
		check((out.get_node(^"Arch") as Sprite2D).texture == FixtureView.FABLE_EXITS[map] and out.get_child_count() == 1, "map %d: its own way out" % map)
		if map == Config.MAP_DUNGEON2:
			continue
		var rect: Rect2i = DungeonGen.shrine_rect(d)
		var shrine: Node2D = view.nodes[rect.position]
		check((shrine.get_node(^"Sprite") as Sprite2D).texture == FixtureView.FABLE_SHRINE and shrine.get_node_or_null(^"FireLight") != null, "the shrine, burning")
		for spec: Array in FixtureView.SHRINE_FLAMES:
			var large: bool = spec[0]
			var flame_name: String = spec[2]
			var flame: Sprite2D = shrine.get_node_or_null(NodePath(flame_name)) as Sprite2D
			check(flame != null and flame.texture == FixtureView.heretic_flame(large), "%s: its flame" % flame_name)
		for y: int in range(rect.position.y, rect.end.y):
			for x: int in range(rect.position.x, rect.end.x):
				d.set_value(WorldData.Layer.PLACEABLE, Vector2i(x, y), WorldData.PLACEABLE_SHRINE_BROKEN)
		view.update_cell(rect.position)
		var broken: Node2D = view.nodes[rect.position]
		check(broken.name == &"ShrineBroken" and broken.get_child_count() == 1 and (broken.get_node(^"Sprite") as Sprite2D).texture == FixtureView.FABLE_SHRINE_BROKEN,
			"broken: its own picture, no fire")


## What decor `view` shows: tile -> [picture, place, mirrored].
static func _decor_of(view: DecorView) -> Dictionary:
	var out: Dictionary = {}
	for c: Vector2i in view.sprites:
		out[c] = [view.sprites[c].texture, view.sprites[c].position, view.sprites[c].flip_h]
	return out


## The first dungeon's decor (view only): on the floor only where nothing is, inside its tile and off the walls' faces; in the faces
## away from the torches and the way out; after walls are mined, as a fresh view draws it. The second dungeon has none.
func _check_cave_decor() -> void:
	var d: WorldData = DungeonGen.build(1)[0]
	var second: DecorView = add_node(DecorView.new()) as DecorView
	second.setup(DungeonGen.generate2(1))
	check(second.sprites.is_empty(), "the second dungeon has none")
	check_eq(DecorView.cave_textures().size(), DecorView.CAVE_GRAVE + 2, "the floor sheet's pictures and two grave slabs")
	var off: PackedStringArray = []
	var stamped: int = 0
	var seen: Dictionary[int, bool] = {}
	var seen_faces: Dictionary[int, bool] = {}
	for seed: int in range(1, 13):
		var m: WorldData = DungeonGen.build(seed)[0]
		for y: int in m.size.y:
			for x: int in m.size.x:
				var c: Vector2i = Vector2i(x, y)
				var f: int = CaveView.face_decor(m, c)
				if f >= 0:
					seen_faces[f] = true
					if not Walls.is_face(m, c) or DungeonGen.exit_rect(m).grow(1).has_point(c) \
							or m.get_value(WorldData.Layer.PLACEABLE, c + Vector2i(0, -1)) == WorldData.PLACEABLE_WALL_TORCH:
						off.append("face %d: %s" % [seed, c])
				var i: int = DecorView.pick_cave(m, c)
				if i < 0:
					continue
				if DecorView.cave_spots(m.size)[y * m.size.x + x] == 0:
					off.append("floor %d: %s shows a picture update_cell would leave out" % [seed, c])
				seen[i] = true
				var grave: bool = i >= DecorView.CAVE_GRAVE
				var room: Rect2 = Rect2(c.x * 16, (c.y - (1 if grave else 0)) * 16, 16, 32 if grave else 16)
				if Walls.is_face(m, c + Vector2i(0, -1)):
					room = room.grow_side(SIDE_TOP, -Config.FACE_TOP_PX).grow_side(SIDE_BOTTOM, Config.FACE_TOP_PX - 1)  # a wall's top below starts 3 px down
				if Walls.blocks(m, c) or m.get_value(WorldData.Layer.PLACEABLE, c) != 0 or not room.encloses(Rect2(DecorView.cave_position(m, c, i), DecorView.cave_textures()[i].get_size())):
					off.append("floor %d: %s picture %d" % [seed, c, i])
				var looks: PackedInt32Array = DecorView.cave_looks(m.size)
				for n: int in 25:
					var o: Vector2i = c + Vector2i(n % 5 - 2, n / 5 - 2)
					if o != c and not grave and DecorView.pick_cave(m, o) == i and looks[o.y * m.size.x + o.x] == looks[c.y * m.size.x + c.x]:
						stamped += 1
	check(off.is_empty(), "decor on free floor and free faces only: %s" % ", ".join(off.slice(0, 5)))
	check_eq(stamped, 0, "no two floor pieces within 2 tiles look the same")
	check(seen.size() == DecorView.cave_textures().size() and seen_faces.size() == CaveView.FACE_DECOR_WEIGHTS.size(), "every picture is used in 12 dungeons (%d, %d)" % [seen.size(), seen_faces.size()])
	var view: DecorView = add_node(DecorView.new()) as DecorView
	var cave: CaveView = add_node(CaveView.new()) as CaveView
	view.setup(d)
	cave.setup(d)
	var before: Dictionary = _decor_of(view)
	check(before.size() > 20 and cave.faces.size() > 5, "seed 1 has decor (%d on the floor, %d in the faces)" % [before.size(), cave.faces.size()])
	# One hit on a decorated wall: the same picture's fallen-in look (the sheet's lower row) under the crack, in the old place.
	var ruined: int = 0
	var moved_faces: int = 0
	for c: Vector2i in cave.faces.keys():
		var wall: Vector2i = c + Vector2i(0, -1)
		if Walls.hardness(d, wall) == Walls.UNBREAKABLE:
			continue
		var whole: Rect2 = cave.faces[c].region_rect
		var value: int = d.get_value(WorldData.Layer.WALL, wall)
		d.set_value(WorldData.Layer.WALL, wall, Walls.pack(Walls.kind_at(d, wall), 1))
		cave.redraw_wall(wall)
		ruined += 1 if cave.faces[c].region_rect == Rect2(whole.position + Vector2(0, whole.size.y), whole.size) and cave.verify()["overlay_mismatches"] == 0 else 0
		d.set_value(WorldData.Layer.WALL, wall, value)
		cave.redraw_wall(wall)
		var pick: int = CaveView.face_decor(d, c)
		for side: Vector2i in [wall + Vector2i(-1, 0), wall + Vector2i(1, 0)]:
			value = d.get_value(WorldData.Layer.WALL, side)
			var below: Vector2i = side + Vector2i(0, 1)
			var thing: int = d.get_value(WorldData.Layer.PLACEABLE, below)
			d.set_value(WorldData.Layer.WALL, side, 0)
			d.set_value(WorldData.Layer.PLACEABLE, below, WorldData.PLACEABLE_TORCH)
			if cave.faces[c].region_rect != whole or CaveView.face_decor(d, c) != pick:
				moved_faces += 1
			d.set_value(WorldData.Layer.PLACEABLE, below, thing)
			d.set_value(WorldData.Layer.WALL, side, value)
	check(ruined > 5 and moved_faces == 0, "%d struck walls' niches have fallen in; a wall mined beside one and a torch put there leave it" % ruined)
	# A torch put down takes its own tile's decor (a grave's: both its tiles) and leaves every other tile's; taken up, all is back.
	var moved: PackedStringArray = []
	for y: int in d.size.y:
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			if not DecorView.free_floor(d, c):
				continue
			d.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_TORCH)
			view.update_cell(c)
			var want: Dictionary = before.duplicate()
			want.erase(c)
			if DecorView.cave_textures().find(before.get(c + Vector2i(0, 1), [null])[0]) >= DecorView.CAVE_GRAVE:
				want.erase(c + Vector2i(0, 1))
			if _decor_of(view) != want:
				moved.append(str(c))
			d.set_value(WorldData.Layer.PLACEABLE, c, 0)
			view.update_cell(c)
	check(moved.is_empty() and _decor_of(view) == before, "a torch changes the decor of its own tile only: %s" % ", ".join(moved.slice(0, 5)))
	var mined: int = 0
	for c: Vector2i in Walls.wall_cells(d):
		if mined < 80 and Walls.hardness(d, c) != Walls.UNBREAKABLE and (c.x * 7 + c.y * 5) % 3 == 0 and Walls.is_face(d, c + Vector2i(0, 1)):
			mined += 1
			d.set_value(WorldData.Layer.WALL, c, 0)
			cave.redraw_wall(c)
			view.update_cell(c)
	var torch: Vector2i = before.keys()[0]
	d.set_value(WorldData.Layer.PLACEABLE, torch, WorldData.PLACEABLE_TORCH)
	view.update_cell(torch)
	check(not view.sprites.has(torch), "a torch put down covers the tile's decor")
	var fresh: DecorView = add_node(DecorView.new()) as DecorView
	fresh.setup(d)
	check(mined > 10 and _decor_of(view) == _decor_of(fresh) and _decor_of(view) != before, "%d walls mined: the floor's decor as a fresh view draws it" % mined)
	check_eq(cave.verify()["overlay_mismatches"], 0, "and the faces'")


## A wall torch falls after its wall (Mining.strike's edits in their order): the faces are looked at again when it is gone, so the rock behind
## shows what a fresh view draws there.
func _check_torch_wall_faces() -> void:
	var w: GameWorld = _world_node(Config.MAP_DUNGEON)
	w.generate(1)
	var d: WorldData = w.data
	var fell: int = 0
	var bared: int = 0
	var off: PackedStringArray = []
	for c: Vector2i in Walls.wall_cells(d):
		if d.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_WALL_TORCH or Walls.hardness(d, c) == Walls.UNBREAKABLE:
			continue
		for side: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0)]:
			if Walls.hardness(d, c + side) != Walls.UNBREAKABLE:
				w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c + side, 0))
		w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, Walls.pack(Walls.kind_at(d, c), Walls.max_hits(d, c) - 1)))
		var r: Mining.Result = Mining.strike(d, Vector2(c * Config.TILE) + Vector2(8, 40), "cleric", Inventory.new(), c + Vector2i(0, 1))  # struck on its face
		for e: EditLog.WorldEdit in r.edits:
			w.apply_edit(e)
		if r.broken != [c] or d.get_value(WorldData.Layer.PLACEABLE, c) != 0:
			off.append("%s stands" % c)
		fell += 1
		bared += 1 if CaveView.face_decor(d, c) >= 0 else 0
		if w.cave.verify()["overlay_mismatches"] != 0:
			off.append(str(c))
	check(fell > 5 and bared > 0 and off.is_empty(), "%d torches' walls mined (%d bare a decorated face): drawn as a fresh view: %s" % [fell, bared, ", ".join(off)])


## Perf [6]: a miner's strikes (Mining.strike's edits: walls hit and broken, their ores, torches and drops) through GameWorld.apply_edits (the
## cave redrawn once a strike) draw what they draw edit by edit through apply_edit: the same tiles, and the same ore, crack, face and corrupted
## floor sprites in the same child order (a faced wall's top crack overlaps the tile above), in both dungeons.
func _check_strike_batched() -> void:
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		var one: GameWorld = _world_node(map)
		var all: GameWorld = _world_node(map)
		var d: WorldData = one.data
		var targets: Array[Vector2i] = _strike_targets(d, 24)
		var inv: Array[Inventory] = [Inventory.new(), Inventory.new()]
		var written: Array[int] = [one.cave.cells_written, all.cave.cells_written]
		var edits: int = 0
		var broken: int = 0
		var off: PackedStringArray = []
		for round: int in 3:  # the miner's 2 hits on a 6-hit rock: cracked, cracked more, broken
			for c: Vector2i in targets:
				var feet: Vector2 = Vector2(c * Config.TILE) + Vector2(8, 40)
				var r: Mining.Result = Mining.strike(d, feet, Mining.MINER_CLASS, inv[0], c + Vector2i(0, 1))  # on its face
				for e: EditLog.WorldEdit in r.edits:
					one.apply_edit(e)
				all.apply_edits(Mining.strike(all.data, feet, Mining.MINER_CLASS, inv[1], c + Vector2i(0, 1)).edits)
				edits += r.edits.size()
				broken += r.broken.size()
				var pairs: Array[Array] = [[one.cave.overlays, all.cave.overlays], [one.cave.face_layer, all.cave.face_layer],
					[one.cave.patch_layer, all.cave.patch_layer]]
				for pair: Array in pairs:
					var a: Node = pair[0]
					var b: Node = pair[1]
					if _sprites_of(a) != _sprites_of(b) and off.size() < 5:
						off.append("%s after %s round %d" % [a.name, c, round])
			if one.cave.view_hash() != all.cave.view_hash():
				off.append("tiles round %d" % round)
		var label: String = "dungeon2" if map == Config.MAP_DUNGEON2 else "dungeon1"
		check(targets.size() == 24 and broken > 40 and off.is_empty() and d.layers == all.data.layers,
			"%s: %d strikes (%d edits, %d walls broken) batched = edit by edit: %s" % [label, targets.size() * 3, edits, broken, ", ".join(off)])
		var v: Dictionary[String, int] = all.cave.verify()
		check(v["mismatches"] == 0 and v["overlay_mismatches"] == 0, "%s: batched = the data %s" % [label, v])
		var each: int = one.cave.cells_written - written[0]
		var once: int = all.cave.cells_written - written[1]
		check(once * 2 < each, "%s: display cells drawn edit by edit %d, batched %d" % [label, each, once])
		note("%s: %d strikes, %d edits, %d walls broken; display cells drawn edit by edit %d, batched %d" % [label, targets.size() * 3, edits,
			broken, each, once])
		if map == Config.MAP_DUNGEON2:
			check(one.cave.patch_layer.get_child_count() > 0, "%s: corrupted floor drawn (the patches compared)" % label)


## loop 12-23: an edit that only counts a hit up, or takes an ore, draws no tile again and leaves the picture a full redraw gives; the edits of
## one frame on a guest (CaveView.batch_frame) are drawn once at its end, or when the view is read.
func _check_same_kind() -> void:
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		var label: String = "dungeon %d" % map
		var w: GameWorld = _world_node(map)
		var full: GameWorld = _world_node(map)
		var drawn: int = w.cave.cells_written
		var off: PackedStringArray = []
		for c: Vector2i in _strike_targets(w.data, 12):
			for hits: int in range(1, Walls.max_hits(w.data, c)):
				var e: EditLog.WorldEdit = EditLog.WorldEdit.new(WorldData.Layer.WALL, c, Walls.pack(Walls.kind_at(w.data, c), hits))
				w.apply_edit(e)
				full.apply_edit(e)
				full.cave.redraw_wall(c)
				full.decor.update_cell(c)
			if Walls.ore_at(w.data, c) != Walls.ORE_NONE:
				var o: EditLog.WorldEdit = EditLog.WorldEdit.new(WorldData.Layer.ORE, c, Walls.ORE_NONE)
				w.apply_edit(o)
				full.apply_edit(o)
				full.cave.redraw_wall(c)
			for pair: Array in [[w.cave.overlays, full.cave.overlays], [w.cave.face_layer, full.cave.face_layer], [w.cave.patch_layer, full.cave.patch_layer]]:
				var a: Node = pair[0]
				var b: Node = pair[1]
				var have: PackedStringArray = _sprites_of(a)
				var want: PackedStringArray = _sprites_of(b)
				if a == w.cave.patch_layer:  # a full redraw makes them again, at the end; they never overlap, so their order shows nothing
					have.sort()
					want.sort()
				if have != want and off.size() < 5:
					off.append("%s after %s" % [a.name, c])
		check_eq(w.cave.cells_written, drawn, "%s: hits draw no tile again" % label)
		check(off.is_empty() and w.cave.view_hash() == full.cave.view_hash() and w.decor.sprites.keys() == full.decor.sprites.keys(),
			"%s: and leave the picture of a full redraw: %s" % [label, ", ".join(off)])
		check_eq(w.cave.verify()["overlay_mismatches"], 0, "%s: the overlays are the data's" % label)
		# One frame of a guest: nothing drawn until it ends; reading the view ends it too.
		var walls: Array[Vector2i] = _strike_targets(w.data, 3)
		for c: Vector2i in walls:
			var gone: EditLog.WorldEdit = EditLog.WorldEdit.new(WorldData.Layer.WALL, c, 0)
			w.cave.batch_frame()
			w.apply_edit(gone)
			full.apply_edit(gone)
		check_eq(w.cave.cells_written, drawn, "%s: a frame's edits wait for its end" % label)
		check_eq(w.cave.view_hash(), full.cave.view_hash(), "%s: read: drawn" % label)
		check(w.cave.cells_written > drawn, "%s: (tiles, this time)" % label)
		# Nobody reads the view: the frame's own end draws it.
		var runs: int = w.cave.batches_run
		for c: Vector2i in _strike_targets(w.data, 3):
			w.cave.batch_frame()
			w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, 0))
		check_eq(w.cave.batches_run, runs, "%s: nothing drawn within the frame" % label)
		await await_frames(1)
		check(w.cave.batches_run == runs + 1 and not w.cave._batch, "%s: once at its end, unasked" % label)
	# The top crack of a wall one tile thick stays off the floor north of it, and an ore under a built wall is cut like the tiles are drawn.
	var one: GameWorld = _world_node(Config.MAP_DUNGEON)
	var at: Vector2i = one.data.size / 2
	for y: int in range(-3, 4):
		for x: int in range(-2, 3):
			one.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, at + Vector2i(x, y), 0))
	one.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, at, Walls.pack(Walls.KIND_ROCK, 5)))
	var top: Sprite2D = one.cave.cracks[at][0]
	check_eq(top.position.y + top.offset.y, float(at.y * Config.TILE + CaveView.ORE_FLOOR_RIM_PX), "the top crack starts under the floor's rim")
	check_eq(CaveView.ore_top_cut(one.data, at), CaveView.ORE_FLOOR_RIM_PX, "an ore there is cut")
	one.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, at + Vector2i(0, -1), Walls.pack(Walls.KIND_STONE, 0)))
	check_eq(CaveView.ore_top_cut(one.data, at), CaveView.ORE_FLOOR_RIM_PX, "under a built wall too (the tiles draw floor there)")
	one.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, at + Vector2i(0, -1), Walls.pack(Walls.KIND_ROCK, 0)))
	top = one.cave.cracks[at][0]
	check(not top.region_enabled and top.offset.y == 0.0, "rock north of it: whole again")
	check_eq(one.cave.verify()["overlay_mismatches"], 0, "the overlays are the data's")


## A dungeon's picture made a little at a time (CaveView.begin, draw_on), with edits before it, amid it and after: the picture of one made at once.
func _check_drawn_later() -> void:
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		var label: String = "dungeon %d, later" % map
		var w: GameWorld = _world_node(map)
		var full: GameWorld = _world_node(map)
		w.cave.begin(w.data)
		check(w.cave.faces.is_empty() and w.cave.ores.is_empty() and w.cave.chunk_count() == 0, "%s: nothing drawn yet" % label)
		var amid: Dictionary[int, int] = {}
		var steps: int = 0
		var walls: Array[Vector2i] = _strike_targets(w.data, 40)
		while w.cave.draw_on(0):
			if steps % 60 == 0 and not walls.is_empty():
				var c: Vector2i = walls.pop_back()
				var hits: int = Walls.pack(Walls.kind_at(w.data, c), 1)
				var gone: Array[EditLog.WorldEdit] = [EditLog.WorldEdit.new(WorldData.Layer.WALL, c, 0 if steps % 120 == 0 else hits),
					EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, c + Vector2i(0, 1), 0)]
				w.apply_edits(gone)
				full.apply_edits(gone)
				amid[w.cave.stage] = 1
			steps += 1
		check(amid.has(CaveView.Stage.CELLS) and amid.has(CaveView.Stage.WALLS), "%s: setup: edits in both long stages (%s)" % [label, amid.keys()])
		check_eq(w.cave.stage, CaveView.Stage.DONE, "%s: whole in the end" % label)
		for pair: Array in [[w.cave.overlays, full.cave.overlays], [w.cave.face_layer, full.cave.face_layer], [w.cave.patch_layer, full.cave.patch_layer]]:
			var a: Node = pair[0]
			var b: Node = pair[1]
			check_eq(_sprites_of(a), _sprites_of(b), "%s: %s as drawn at once" % [label, a.name])
		check_eq(w.cave.view_hash(), full.cave.view_hash(), "%s: and its tiles" % label)
		check_eq(w.cave.verify(), full.cave.verify(), "%s: and what is amiss (nothing)" % label)
		# What reads it, and whoever comes, has it whole.
		w.cave.begin(w.data)
		check_eq(w.view_hash(), full.view_hash(), "%s: read: drawn" % label)
		w.visible = false
		w.cave_later = true
		w.load_data(w.data)
		check_eq(w.cave.stage, CaveView.Stage.CELLS, "%s: loaded hidden: not yet" % label)
		w.visible = true
		check_eq(w.cave.stage, CaveView.Stage.DONE, "%s: shown: whole" % label)
		w.load_data(w.data)
		check_eq(w.cave.stage, CaveView.Stage.DONE, "%s: loaded while it is shown: at once" % label)


## Up to `n` walls the miner breaks with open floor two tiles below (its feet there): ores, torches and walls by the corrupted floor first.
static func _strike_targets(d: WorldData, n: int) -> Array[Vector2i]:
	var first: Array[Vector2i] = []
	var rest: Array[Vector2i] = []
	for c: Vector2i in Walls.wall_cells(d):
		var below: Vector2i = c + Vector2i(0, 2)
		if Walls.hardness(d, c) > Config.HARDNESS_CAP_MINER or not Walls.is_face(d, c + Vector2i(0, 1)) or not d.in_bounds(below) \
				or Walls.is_wall(d, below) or Walls.is_face(d, below):
			continue
		var near: bool = Walls.ore_at(d, c) != Walls.ORE_NONE or d.get_value(WorldData.Layer.PLACEABLE, c) != 0 or Purify.is_corrupted(d, below)
		(first if near else rest).append(c)
	var out: Array[Vector2i] = []
	for c: Vector2i in first + rest:
		if out.size() < n and out.all(func(o: Vector2i) -> bool: return absi(o.x - c.x) > 2 or absi(o.y - c.y) > 2):
			out.append(c)
	return out


## A sprite layer's children in order: name, place, picture, cell, mirroring, shift and glints.
static func _sprites_of(layer: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	for n: Node in layer.get_children():
		var s: Sprite2D = n as Sprite2D
		out.append("%s %s %d %s %s %s %s %d" % [s.name, s.position, s.texture.get_instance_id() if s.texture != null else 0, s.region_enabled, s.region_rect, s.flip_h,
			s.offset, s.get_child_count()])
	return out


# --- generator -------------------------------------------------------------------------------

func _check_generator_rules(by: DungeonSet, seeds: int) -> void:
	var bad: Dictionary[String, int] = {}
	var fallbacks: int = 0
	var arrival_two: int = 0
	var notes_kept: PackedStringArray = []
	var view: CaveView = add_node(CaveView.new()) as CaveView
	for seed: int in range(1, seeds + 1):
		var built: Array = DungeonGen.build(seed, by.sizes[Config.MAP_DUNGEON])
		var d: WorldData = built[0]
		var lay: DungeonGen.Layout = built[1]
		_count(bad, "size / map id", d.size != by.sizes[Config.MAP_DUNGEON] or d.map_id != Config.MAP_DUNGEON)
		_count(bad, "rooms", lay.rooms.size() < 4)
		var b: int = Config.DUNGEON_BORDER_TILES
		var border_ok: bool = true
		for y: int in d.size.y:
			for x: int in d.size.x:
				var edge: bool = x < b or y < b or x >= d.size.x - b or y >= d.size.y - b
				if edge and (Walls.kind_at(d, Vector2i(x, y)) != Walls.KIND_BEDROCK or Walls.hardness(d, Vector2i(x, y)) != Walls.UNBREAKABLE):
					border_ok = false
		_count(bad, "bedrock border", not border_ok)
		var exit: Rect2i = DungeonGen.exit_rect(d)
		var exit_ok: bool = exit.size == Config.EXIT_FOOTPRINT
		for x: int in range(exit.position.x, exit.end.x):
			var c: Vector2i = Vector2i(x, exit.position.y)
			exit_ok = exit_ok and Walls.is_face(d, c) and Walls.hardness(d, c + Vector2i(0, -1)) == Walls.UNBREAKABLE
		_count(bad, "exit on faces under unbreakable rock", not exit_ok)
		var arrival: Vector2 = DungeonGen.arrival_point(d)
		var a_cell: Vector2i = Aim.feet_cell(arrival)
		_count(bad, "arrival open", not Movement.can_stand(d, arrival) or Walls.blocks(d, a_cell))
		_count(bad, "arrival next to the exit", a_cell.y != exit.end.y or not (a_cell.x >= exit.position.x - 1 and a_cell.x <= exit.end.x))
		var standing: Dictionary[Vector2i, bool] = DungeonGen.reachable(d, a_cell)
		var shrine: Rect2i = DungeonGen.shrine_rect(d)
		var shrine_ok: bool = shrine.size == Config.SHRINE_FOOTPRINT
		var shrine_reached: bool = false
		for y: int in range(shrine.position.y, shrine.end.y):
			for x: int in range(shrine.position.x, shrine.end.x):
				shrine_ok = shrine_ok and not Walls.blocks(d, Vector2i(x, y))
		for c: Vector2i in standing:
			if shrine.grow(1).has_point(c):
				shrine_reached = true
		_count(bad, "shrine spot on open floor", not shrine_ok)
		_count(bad, "shrine reachable from the arrival", not shrine_reached)
		# Every open floor tile is reachable (no sealed pockets).
		var open_tiles: int = 0
		for y: int in d.size.y:
			for x: int in d.size.x:
				if not Movement.is_blocked(d, Vector2i(x, y)):
					open_tiles += 1
		_count(bad, "all open floor connected", open_tiles != standing.size())
		# Ore veins: in breakable rock, every vein minable from where players walk, both kinds present.
		var veins: Array[Array] = _veins(d)
		var kinds: Dictionary[int, bool] = {}
		var vein_ok: bool = true
		for vein: Array in veins:
			var reachable_vein: bool = false
			for item: Variant in vein:
				var c: Vector2i = item
				kinds[Walls.ore_at(d, c)] = true
				vein_ok = vein_ok and Walls.kind_at(d, c) == Walls.KIND_ROCK and Walls.max_hits(d, c) > 0
				if DungeonGen.minable_from(d, c, standing):
					reachable_vein = true
			vein_ok = vein_ok and reachable_vein
		_count(bad, "ore veins in rock, each minable from reachable floor", not vein_ok)
		_count(bad, "both ore kinds", not (kinds.has(Walls.ORE_COPPER) and kinds.has(Walls.ORE_IRON)))
		var torch_ok: bool = true
		var torches: int = 0
		var grid: PackedByteArray = d.layers[WorldData.Layer.PLACEABLE]
		for i: int in grid.size():
			if grid[i] == WorldData.PLACEABLE_WALL_TORCH:
				torches += 1
				var c: Vector2i = Vector2i(i % d.size.x, i / d.size.x)
				torch_ok = torch_ok and Walls.kind_at(d, c) == Walls.KIND_ROCK and Walls.is_face(d, c + Vector2i(0, 1)) \
					and Walls.ore_at(d, c) == Walls.ORE_NONE
		_count(bad, "wall torches on faced rock (at least 2)", not torch_ok or torches < 2)
		# M3-fix: every room whose north wall still has a torch spot has a wall torch; the arrival room
		# always has one, and each side of the stairs that has a spot has its torch on that side.
		var rooms_lit: bool = true
		var arrival_lit: bool = true
		for r: int in lay.rooms.size():
			var room: Rect2i = lay.rooms[r]
			var is_arrival: bool = r == lay.arrival_room
			var lit: Array[int] = []
			var spots: Array[int] = []
			for x: int in range(room.position.x, room.end.x):
				var c: Vector2i = Vector2i(x, room.position.y - 1)
				if d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_WALL_TORCH:
					lit.append(x)
				elif DungeonGen.wall_torch_spot_ok(d, c) and not (is_arrival and x >= exit.position.x - 1 and x <= exit.end.x):
					spots.append(x)
			rooms_lit = rooms_lit and not (lit.is_empty() and not spots.is_empty())
			if is_arrival:
				arrival_lit = arrival_lit and not lit.is_empty()
				arrival_two += 1 if lit.size() >= 2 else 0
				for west: bool in [true, false]:
					var side_lit: bool = false
					var side_spot: bool = false
					for x: int in lit:
						side_lit = side_lit or (x < exit.position.x) == west
					for x: int in spots:
						side_spot = side_spot or (x < exit.position.x) == west
					arrival_lit = arrival_lit and not (side_spot and not side_lit)
		_count(bad, "every room with a wall torch spot has a wall torch", not rooms_lit)
		_count(bad, "arrival room lit (a wall torch, one per side of the stairs that has a spot)", not arrival_lit)
		_count(bad, "floor layer unused", d.count_value(WorldData.Layer.FLOOR, 0) != d.size.x * d.size.y)
		view.setup(d)
		var v: Dictionary[String, int] = view.verify()
		_count(bad, "cave view = rule (no mismatch, nothing missing, overlays)", v["mismatches"] + v["missing"] + v["overlay_mismatches"] != 0)
		fallbacks += v["fallbacks"]
		if seed <= 3:
			notes_kept.append("seed %d: %d rooms, %d ore tiles, %d wall torches, %d open tiles" % [seed, lay.rooms.size(),
				Walls.ore_cells(d).size(), torches, standing.size()])
	for rule: String in ["size / map id", "rooms", "bedrock border", "exit on faces under unbreakable rock", "arrival open",
			"arrival next to the exit", "shrine spot on open floor", "shrine reachable from the arrival", "all open floor connected",
			"ore veins in rock, each minable from reachable floor", "both ore kinds", "wall torches on faced rock (at least 2)",
			"every room with a wall torch spot has a wall torch",
			"arrival room lit (a wall torch, one per side of the stairs that has a spot)", "floor layer unused", "cave view = rule (no mismatch, nothing missing, overlays)"]:
		check_eq(bad.get(rule, 0), 0, "%d seeds, wide %s: %s" % [seeds, by.wide, rule])
	check(fallbacks <= seeds, "generated dungeons rarely need a fallback tile (%d display cells in %d seeds)" % [fallbacks, seeds])
	note("dungeon rules over %d seeds; fallback display cells in all: %d; arrival rooms with two wall torches: %d" % [
		seeds, fallbacks, arrival_two])
	for line: String in notes_kept:
		note(line)


static func _count(bad: Dictionary[String, int], rule: String, broken: bool) -> void:
	var n: int = bad.get(rule, 0)
	bad[rule] = n + (1 if broken else 0)


## Ore tiles grouped into veins (4-neighbour runs of the same ore).
static func _veins(d: WorldData) -> Array[Array]:
	var seen: Dictionary[Vector2i, bool] = {}
	var out: Array[Array] = []
	for c: Vector2i in Walls.ore_cells(d):
		if seen.has(c):
			continue
		var vein: Array[Vector2i] = [c]
		seen[c] = true
		var i: int = 0
		while i < vein.size():
			for step: Vector2i in DungeonGen.STEPS:
				var n: Vector2i = vein[i] + step
				if not seen.has(n) and Walls.ore_at(d, n) == Walls.ore_at(d, c):
					seen[n] = true
					vein.append(n)
			i += 1
		out.append(vein)
	return out


func _check_determinism() -> void:
	var a: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var b: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	check_eq(a.content_hash(), b.content_hash(), "same seed, same dungeon")
	check_ne(a.content_hash(), DungeonGen.generate(Config.DEFAULT_SEED + 1).content_hash(), "another seed, another dungeon")
	check_eq(a.content_hash(), DungeonGen.GOLDEN_HASH, "seed %d dungeon unchanged (update DungeonGen.GOLDEN_HASH on purpose)" %
		Config.DEFAULT_SEED)
	check_ne(a.content_hash(), SurfaceGen.generate(Config.DEFAULT_SEED).content_hash(), "the dungeon is not the surface")
	check_eq(DungeonGen.seeds_digest(), DungeonGen.SEEDS_GOLDEN, "M3b: the dungeons of seeds 1..%d unchanged (DungeonGen.SEEDS_GOLDEN, --smoke)" %
		DungeonGen.SEEDS_DIGEST_COUNT)


## A dungeon to live in (DungeonGen.fresh) is build's in all it holds, and digging in it leaves the one kept for those who only look.
func _check_fresh() -> void:
	for by: DungeonSet in [DungeonSet.OLD, DungeonSet.WIDE]:
		for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
			var want: WorldData = DungeonGen.build(77, by.sizes[map], map)[0]
			var have: WorldData = DungeonGen.fresh(77, by.sizes[map], map)
			var kept: WorldData = DungeonGen.as_made(77, by.sizes[map], map)[0]
			var other: PackedStringArray = []
			for v: Dictionary in want.get_property_list():
				var called: String = v["name"]
				var usage: int = v["usage"]
				if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not called.begins_with("_blocked") and want.get(called) != have.get(called):  # (worked out when it is asked for)
					other.append(called)
			check(other.is_empty(), "dungeon %d of %s: as build makes it (%s)" % [map, by.sizes[map], ", ".join(other)])
			for layer: int in WorldData.LAYER_COUNT:
				have.set_value(layer, Vector2i(3, 3), want.get_value(layer, Vector2i(3, 3)) + 1)
			check(have.content_hash() != want.content_hash() and kept.content_hash() == want.content_hash(), "and dug in, the kept one stays")
			if map == Config.MAP_DUNGEON2:
				var layout: DungeonGen.Layout = DungeonGen.build(77, by.sizes[map], map)[1]
				check_eq(DungeonGen.boss2_room(77, by.sizes[map]), layout.rooms[layout.boss_room], "the second boss's room is the kept one's")


## The surface's decor laid out at once is what looking at every tile gives, and every square of it is new.
func _check_surface_decor() -> void:
	for kind: Village.Kind in [Village.Kind.NONE, Village.Kind.RIVER]:
		var d: WorldData = SurfaceGen.generate(77, Config.MAP_SIZE, kind)
		var once: DecorView = add_node(DecorView.new()) as DecorView
		var each: DecorView = add_node(DecorView.new()) as DecorView
		once.setup(d)
		each.data = d
		for y: int in d.size.y:
			for x: int in d.size.x:
				each.update_cell(Vector2i(x, y))
		check(once.sprites.size() > 500 and once.sprites.keys() == each.sprites.keys(), "the same tiles have some")
		check(once.sprites.keys().all(func(c: Vector2i) -> bool: return once.sprites[c].texture == each.sprites[c].texture and once.sprites[c].position == each.sprites[c].position),
			"the same pictures in the same places")
		var squares: Array[Vector2i] = once.changed.keys()
		var all: Array[Vector2i] = each.changed.keys().filter(func(k: Vector2i) -> bool: return d.in_bounds(k * DecorView.SQUARE))  # a face hangs below the last row
		squares.sort()
		all.sort()
		check(squares == all and squares.size() == ceili(float(d.size.x) / DecorView.SQUARE) * ceili(float(d.size.y) / DecorView.SQUARE), "every square is new")
		var was: int = once.revision
		once.setup(d)
		check(once.changed.values().all(func(r: int) -> bool: return r > was), "and again when it is laid out again")


## R112: the wide dungeons are the same everywhere too, known by their size, and their heretics come from outside the arrival room, far enough
## off; an old one is read by the old numbers.
func _check_wide_set() -> void:
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		var size: Vector2i = DungeonSet.WIDE.sizes[map]
		var built: Array = DungeonGen.build(Config.DEFAULT_SEED, size, map)
		var d: WorldData = built[0]
		check_eq(d.content_hash(), DungeonGen.WIDE_GOLDEN[map], "the wide dungeon of map %d unchanged (DungeonGen.WIDE_GOLDEN)" % map)
		check_eq(DungeonGen.seeds_digest(DungeonGen.SEEDS_DIGEST_COUNT, map, DungeonSet.WIDE), DungeonGen.WIDE_SEEDS_GOLDEN[map], "and other seeds'")
		check(DungeonSet.of(size) == DungeonSet.WIDE and DungeonSet.of(DungeonSet.OLD.sizes[map]) == DungeonSet.OLD, "map %d: the set by the size" % map)
	var bad: PackedStringArray = []
	var all: Dictionary[int, int] = {}
	var deep: Dictionary[int, int] = {}
	for seed: int in range(1, WIDE_SEEDS + 1):
		for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
			var built: Array = DungeonGen.build(seed, DungeonSet.WIDE.sizes[map], map)
			var d: WorldData = built[0]
			var l: DungeonGen.Layout = built[1]
			var dist: Dictionary[Vector2i, int] = Arena.arrival_distances(d)
			var cells: Array[Vector2i] = Arena.dungeon_spawn_cells(d)
			if cells.size() < 200:
				bad.append("%d/%d: %d spawn tiles" % [seed, map, cells.size()])
			all[map] = all.get(map, 0) + cells.size()
			for c: Vector2i in cells:
				deep[map] = deep.get(map, 0) + (1 if dist[c] >= Config.WIDE_ELITE_DEEP_TILES else 0)
			for c: Vector2i in cells:
				if dist[c] < Config.WIDE_SPAWN_ARRIVAL_MIN_TILES or l.rooms[l.arrival_room].has_point(c):
					bad.append("%d/%d: %s by the arrival" % [seed, map, c])
					break
	check(bad.is_empty(), "%d seeds: the wide dungeons' spawn tiles: %s" % [WIDE_SEEDS, ", ".join(bad.slice(0, 6))])
	for map: int in all:
		var share: float = float(deep[map]) / all[map]
		var usual: float = 0.64 if map == Config.MAP_DUNGEON else 0.80
		check_between(share, usual - 0.04, usual + 0.04, "map %d: as many of them are an elite's as in the old dungeons" % map)
	var arena: Arena = Arena.new()
	arena.setup(DungeonGen.generate(1, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON]), 1)
	var least: int = 9999
	var steps: Dictionary[Vector2i, int] = Arena.arrival_distances(arena.data)
	for c: Vector2i in arena.deep_cells():
		least = mini(least, steps[c])
	check_eq(least, Config.WIDE_ELITE_DEEP_TILES, "and the arena goes by it")


func _check_surface_entrance() -> void:
	var bad: int = 0
	for seed: int in range(1, SEEDS + 1):
		var s: WorldData = SurfaceGen.generate(seed)
		var e: Rect2i = SurfaceGen.entrance_rect(s)
		if e.size != Config.ENTRANCE_FOOTPRINT or s.footprints(WorldData.PLACEABLE_ENTRANCE).size() != 1:
			bad += 1
			continue
		var return_point: Vector2 = DungeonGen.arrival_below(e)
		if not Movement.can_stand(s, return_point) or SafeZone.for_world(s).is_in_safe_zone(Vector2(e.get_center() * Config.TILE)):
			bad += 1
		for y: int in range(e.position.y, e.end.y):
			for x: int in range(e.position.x, e.end.x):
				if not Movement.is_blocked(s, Vector2i(x, y)):
					bad += 1
	check_eq(bad, 0, "%d seeds: one entrance, blocked, outside the light, open ground south of it" % SEEDS)
	var s1: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	check_eq(SurfaceGen.entrance_rect(s1).position, s1.altar_rect.position + Config.ENTRANCE_OFFSET_TILES,
		"seed 1: the entrance is at its preferred spot")
	check_eq(WorldItems.gatherable_cells(s1).size(), 74, "seed 1: the gatherables are as in M2b (74)")
	check(not WorldItems.in_reach(Vector2(1016, 760), SurfaceGen.entrance_rect(s1).position), "not next to the altar")


# --- cave view -------------------------------------------------------------------------------

func _check_cave_view() -> void:
	DungeonGen.generate(Config.DEFAULT_SEED)  # warm-up
	var t0: int = Time.get_ticks_usec()
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var gen_ms: float = (Time.get_ticks_usec() - t0) / 1000.0
	var view: CaveView = add_node(CaveView.new()) as CaveView
	var t1: int = Time.get_ticks_usec()
	view.setup(d)
	var view_ms: float = (Time.get_ticks_usec() - t1) / 1000.0
	note("seed 1 dungeon: generate %.1f ms, cave view setup %.1f ms (headless)" % [gen_ms, view_ms])
	var v: Dictionary[String, int] = view.verify()
	check(v["missing"] == 0 and v["mismatches"] == 0 and v["overlay_mismatches"] == 0 and v["cells"] == 65 * 49,
		"seed 1 cave: every display cell drawn by the rule %s" % v)
	check_eq(view.ores.size(), Walls.ore_cells(d).size(), "an ore overlay per ore tile")
	# Random edits (breaking and damaging walls next to open floor), each redrawn in place: the view
	# must equal a fresh one of the same data.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 33
	var walls: Array[Vector2i] = []
	for c: Vector2i in Walls.wall_cells(d):
		if Walls.kind_at(d, c) == Walls.KIND_ROCK:
			walls.append(c)
	for i: int in 120:
		var c: Vector2i = walls[rng.randi_range(0, walls.size() - 1)]
		if not Walls.is_wall(d, c):
			continue
		if rng.randf() < 0.5:
			d.set_value(WorldData.Layer.WALL, c, 0)
			d.set_value(WorldData.Layer.ORE, c, 0)
		else:
			d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_ROCK, rng.randi_range(1, Config.WALL_HITS_ROCK - 1)))
		view.redraw_wall(c)
	var fresh: CaveView = add_node(CaveView.new()) as CaveView
	fresh.setup(d)
	check_eq(view.view_hash(), fresh.view_hash(), "120 edits redrawn in place = a fresh view")
	var plain: int = 0  # R107: plain floor is its place of the one painting, and nothing else is
	var off: int = 0
	var r: Rect2i = view.display_rect()
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			var t: Vector3i = view.drawn_at(Vector2i(x, y))
			var floor_only: bool = view.key_at(Vector2i(x, y)) == CaveView.FLOOR_KEY
			plain += 1 if floor_only else 0
			off += 1 if floor_only != (t == Vector3i(TilesetBuilder.SRC_CAVE_MACRO, posmod(x, 32), posmod(y, 32))) else 0
	check(plain > 100 and off == 0, "%d plain floor cells from the painting (%d wrong)" % [plain, off])
	var v2: Dictionary[String, int] = view.verify()
	check(v2["mismatches"] == 0 and v2["missing"] == 0 and v2["overlay_mismatches"] == 0, "after the edits %s" % v2)
	note("cave view seed 1: %d display cells, %d ore overlays; after 120 random edits %d fallback cells" % [v["cells"],
		view.ores.size(), v2["fallbacks"]])
	# Dense edits on a small cave (walls broken, damaged and put back, every shape the context-picked
	# tiles care about): every 25 edits redrawn in place must equal a fresh view.
	var small: WorldData = _cave(Vector2i(16, 14), [Rect2i(3, 3, 10, 8)])
	var sv: CaveView = add_node(CaveView.new()) as CaveView
	sv.setup(small)
	var differ: int = 0
	for i: int in 800:
		var c: Vector2i = Vector2i(rng.randi_range(2, 13), rng.randi_range(2, 11))
		var roll: float = rng.randf()
		if roll < 0.4:
			small.set_value(WorldData.Layer.WALL, c, 0)
		elif roll < 0.7:
			small.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_ROCK, 0))
		else:
			small.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_ROCK, rng.randi_range(1, Config.WALL_HITS_ROCK - 1)))
		sv.redraw_wall(c)
		if i % 25 == 24:
			var again: CaveView = CaveView.new()
			add_node(again)
			again.setup(small)
			if again.view_hash() != sv.view_hash():
				differ += 1
			again.get_parent().remove_child(again)
			again.free()
	check_eq(differ, 0, "800 dense edits on a small cave: redrawn in place = fresh, at all 32 checkpoints")


# --- collision -------------------------------------------------------------------------------

## A small hand-made cave: bedrock ring, rock inside, `open` rects carved.
static func _cave(size: Vector2i, open: Array[Rect2i]) -> WorldData:
	var d: WorldData = WorldData.new(size)
	d.map_id = Config.MAP_DUNGEON
	for y: int in size.y:
		for x: int in size.x:
			var edge: bool = x == 0 or y == 0 or x == size.x - 1 or y == size.y - 1
			d.set_value(WorldData.Layer.WALL, Vector2i(x, y), Walls.pack(Walls.KIND_BEDROCK if edge else Walls.KIND_ROCK, 0))
	for r: Rect2i in open:
		for y: int in range(r.position.y, r.end.y):
			for x: int in range(r.position.x, r.end.x):
				d.set_value(WorldData.Layer.WALL, Vector2i(x, y), 0)
	return d


func _check_collision() -> void:
	# Room x 3..10, y 3..8: its top row (y 3) is the north wall's face.
	var d: WorldData = _cave(Vector2i(14, 12), [Rect2i(3, 3, 8, 6)])
	check(Movement.is_blocked(d, Vector2i(2, 5)) and Movement.is_blocked(d, Vector2i(5, 2)), "walls block")
	check(Movement.is_blocked(d, Vector2i(5, 3)) and Walls.is_face(d, Vector2i(5, 3)), "the face tile under a wall blocks")
	check(not Movement.is_blocked(d, Vector2i(5, 4)), "the tile below the face is open")
	var start: Vector2 = Vector2(5.5 * 16, 6.5 * 16)
	var p: Vector2 = start
	for i: int in 200:
		p = Movement.step(d, p, Vector2i(0, -1), Config.NET_TICK)
	check_eq(p.y, 4.0 * 16 + Config.FEET_HEIGHT, "walking north stops flush below the face (feet box top on the face's bottom edge)")
	p = start
	for i: int in 200:
		p = Movement.step(d, p, Vector2i(-1, 0), Config.NET_TICK)
	check_eq(p.x, 3.0 * 16 + Config.FEET_HALF_WIDTH, "walking west stops flush at the wall")
	p = start
	for i: int in 200:
		p = Movement.step(d, p, Vector2i(1, 1), Config.NET_TICK)
	check(p.x == 11.0 * 16 - Config.FEET_HALF_WIDTH and p.y == 9.0 * 16, "a diagonal slides into the corner (%s)" % p)
	# A torch does not block; breaking the wall above the face opens the face tile (it is a plain floor
	# tile again once nothing hangs over it).
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(6, 6), WorldData.PLACEABLE_TORCH)
	check(not Movement.is_blocked(d, Vector2i(6, 6)), "a placed torch does not block")
	d.set_value(WorldData.Layer.WALL, Vector2i(5, 2), 0)
	check(Walls.is_face(d, Vector2i(5, 2)) and not Walls.is_face(d, Vector2i(5, 3)) and not Movement.is_blocked(d, Vector2i(5, 3)),
		"mining the wall above a face moves the face up a tile")


## The client's prediction against the host's PlayerSim in the dungeon: random walking into walls and
## faces, replayed from host states with a delay: no correction ever. Both sides step the same
## PlayerSim on the same unedited data, so this checks determinism and the replay bookkeeping only;
## prediction against walls the host broke first is test_net_maps.gd's (M3-fix review note).
func _check_prediction_in_dungeon() -> void:
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var start: Vector2 = DungeonGen.arrival_point(d)
	var host: PlayerSim = PlayerSim.new()
	host.pos = start
	var client: Prediction = Prediction.new()
	client.setup(d, start, RigData.Dir.SOUTH, 0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var queue: Array[Array] = []
	var dir: Vector2i = Vector2i.ZERO
	var blocked_steps: int = 0
	var seq: int = 0
	for t: int in 1500:
		if t % 30 == 0:
			dir = Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
		var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(0, dir)
		var sent: NetProtocol.InputFrame = client.step_frame(f)
		if sent != null:
			seq = sent.seq
			var before: Vector2 = host.pos
			host.step(d, sent.dir, sent.look, -1, Vector2i.ZERO, Config.NET_TICK)
			if dir != Vector2i.ZERO and host.pos.distance_to(before) < 1.0:
				blocked_steps += 1
			var st: NetProtocol.PlayerState = NetProtocol.PlayerState.new()
			st.pos = host.pos
			st.facing = host.facing
			st.walking = host.walking
			st.ack = seq
			st.map = Config.MAP_DUNGEON
			queue.append([t + 6, st])
		while not queue.is_empty() and _due(queue) <= t:
			var item: Array = queue.pop_front()
			var state: NetProtocol.PlayerState = item[1]
			client.reconcile(state)
	check(blocked_steps > 50, "the walk ran into walls and faces (%d blocked steps)" % blocked_steps)
	check_eq(client.max_error_px, 0.0, "prediction = host in the dungeon (never corrected)")
	check(Movement.can_stand(d, host.pos), "the host's player never stood in a wall")


# --- scenes ----------------------------------------------------------------------------------

func _check_world_scene() -> void:
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	w.auto_generate = false
	w.free_camera = false
	w.map_id = Config.MAP_DUNGEON
	add_node(w)
	w.generate(Config.DEFAULT_SEED)
	await await_frames(1)
	check(w.cave != null and w.data.map_id == Config.MAP_DUNGEON and w.altar == null, "a dungeon world: cave view, no altar")
	check_eq(w.lighting.evening.color, Config.DUNGEON_DARK_COLOR, "the dungeon is dark")
	check(not w.lighting.altar_light.is_lit(), "no altar light in the dungeon")
	check(not w.is_in_safe_zone(w.arrival_point()), "nowhere in the dungeon is the safe zone")
	var fx: Dictionary[String, int] = w.fixtures.verify()
	check(fx["mismatches"] == 0 and fx["lights"] == fx["torches"] and fx["torches"] >= 2, "exit, shrine and wall torches drawn %s" % fx)
	check(w.fixtures.nodes.has(DungeonGen.exit_rect(w.data).position) and w.fixtures.nodes.has(DungeonGen.shrine_rect(w.data).position),
		"the exit stairs and the shrine are in the entities")
	# Playtest dungeon1-1: and one small light at the arrival (view only: never the safe zone, checked above), so the first screen is not black.
	check_eq(w.fixtures.arrival_lights.size(), 1, "one arrival light under the exit stairs")
	check_eq(w.lighting.torches.get_child_count(), fx["torches"] + 1, "a light per wall torch and the arrival's under Lighting/Torches")
	if not w.fixtures.arrival_lights.is_empty():
		check(w.fixtures.arrival_lights[0].position.distance_to(w.arrival_point()) <= FixtureView.ARRIVAL_LIGHT_UP_PX,
			"the arrival light over the arrival point")
	w.lighting.set_evening(false)
	check(not w.lighting.torches.visible, "F4 turns the torch lights off with the darkness")
	w.lighting.set_evening(true)
	var s: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	s.auto_generate = false
	s.free_camera = false
	add_node(s)
	s.generate(Config.DEFAULT_SEED)
	await await_frames(1)
	check(s.cave == null and s.fixtures.nodes.has(SurfaceGen.entrance_rect(s.data).position), "the surface draws its entrance")
	check_eq(s.decals.get_child_count(), 1, "and the entrance's debris as a ground decal")
	check(s.decals.get_index() < s.entities.get_index(), "decals under the entities")


func _check_travel_in_main() -> void:
	CliOptions.current().dummies = true  # --dummies (R92: a plain start has none)
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	CliOptions.current().dummies = false
	check(main.worlds.size() == Config.MAP_COUNT - 1 and not main.worlds[Config.MAP_DUNGEON].visible \
		and not main.worlds[Config.MAP_DUNGEON2].visible, "offline: three maps (R75: the second dungeon), the dungeons hidden")
	var player: Player = main.player
	var surface: GameWorld = main.world
	var dungeon: GameWorld = main.worlds[Config.MAP_DUNGEON]
	var entrance: Rect2i = SurfaceGen.entrance_rect(surface.data)
	check(dungeon.cave.stage != CaveView.Stage.DONE, "its flat picture is not made yet")
	var made: Vector2i = Vector2i(dungeon.cave.stage, dungeon.cave._next)
	player.meal.foes = true
	main._draw_caves()
	check_eq(Vector2i(dungeon.cave.stage, dungeon.cave._next), made, "nor gone on with while a foe is after him")
	player.meal.foes = false
	main._draw_caves()
	check_ne(Vector2i(dungeon.cave.stage, dungeon.cave._next), made, "else a little each tick")
	player.teleport(DungeonGen.arrival_below(entrance))
	player.test_aim = Vector2(0, -16)
	await _physics(2)
	check(WorldItems.is_portal(surface.data, player.aim_cell), "aiming at the entrance")
	_press(&"interact")
	await _physics(2)
	check_eq(main.current_map, Config.MAP_DUNGEON, "F on the entrance goes down")
	check(player.get_parent() == dungeon.entities and player.data == dungeon.data, "the player is in the dungeon's world")
	check_eq(player.sim_position, dungeon.arrival_point(), "at the arrival point")
	check(dungeon.visible and not surface.visible, "the dungeon shown, the surface hidden")
	check(dungeon.cave.stage == CaveView.Stage.DONE and main.worlds[Config.MAP_DUNGEON2].cave.stage != CaveView.Stage.DONE, "its picture whole at once, the other's not")
	check(main.marker.get_parent() == dungeon and main.marker.map_cells == dungeon.data.size, "the marker moved along")
	check_eq(main.camera.bounds, dungeon.map_rect_px(), "the camera keeps to the dungeon")
	check(main.dummies.size() == 4 and main.dummies[0].get_parent() == surface.entities, "the dummies stay on the surface")
	var p: Vector2 = player.sim_position
	await _physics(2)
	check(WorldItems.is_portal(dungeon.data, player.aim_cell), "the exit stairs are right north of the arrival point")
	_press(&"interact")
	await _physics(2)
	check_eq(main.current_map, Config.MAP_SURFACE, "F on the exit stairs goes up")
	check(player.get_parent() == surface.entities and player.data == surface.data and surface.visible and not dungeon.visible,
		"back in the surface's world")
	check_eq(player.sim_position, DungeonGen.arrival_below(entrance), "just south of the entrance")
	check_ne(p, player.sim_position, "moved")


## M3-fix: a session client that lost its host plays on alone (NetSession.continue_offline) with the
## Player the session made and, if it never went down, the empty dungeon world Main.add_dungeon(false)
## made. F on the entrance must not travel into that empty world (it used to: script errors and a
## player stuck in an empty map), and the session-made player's swings and torch clicks must reach
## Main's offline mining and placing (only spawn() used to connect them).
func _check_offline_after_host_loss() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	var old: GameWorld = main.worlds[Config.MAP_DUNGEON]
	main.worlds.erase(Config.MAP_DUNGEON)
	old.get_parent().remove_child(old)
	old.free()
	main.add_dungeon(false)
	var dungeon: GameWorld = main.worlds[Config.MAP_DUNGEON]
	var surface: GameWorld = main.world
	check(dungeon.data == null, "host loss: the client's dungeon world has no map yet")
	for d: Character in main.dummies:
		d.get_parent().remove_child(d)
		d.free()
	main.dummies.clear()
	main.player.get_parent().remove_child(main.player)
	main.player.free()
	var entrance: Rect2i = SurfaceGen.entrance_rect(surface.data)
	var m: NetMember = NetMember.create(surface.data, surface.entities, 0, 0, "paladin", DungeonGen.arrival_below(entrance),
		RigData.Dir.NORTH)
	main._on_local_player_ready(m.player)
	var p: Player = m.player
	p.local_input = true
	p.controls = true
	p.test_aim = Vector2(0, -16)
	check(p.action_impact.is_connected(main._on_action_impact) and p.place_requested.is_connected(main._on_place_requested),
		"host loss: the session-made player's swings and torch clicks reach Main")
	await _physics(2)
	check(WorldItems.is_portal(surface.data, p.aim_cell), "host loss: aiming at the entrance")
	# Audit 1211 #51: the empty world of a map never received is closed to the prompt and to F's note, like a map with no world.
	check(", ".join(main.prompt_for(p)).contains("닫혀 있음"), "host loss: the prompt says the never-received dungeon is closed (%s)"
		% ", ".join(main.prompt_for(p)))
	main.pick_up()
	await _physics(2)
	check(main.current_map == Config.MAP_SURFACE and surface.visible and not dungeon.visible and p.get_parent() == surface.entities,
		"host loss: F on the entrance of a never-received dungeon stays on the surface")
	check(", ".join(main.hud._note_texts).contains("닫혀"), "host loss: and F says so (%s)" % ", ".join(main.hud._note_texts))
	# Had the client received the dungeon, it goes down and mines and places torches there alone.
	dungeon.load_data(DungeonGen.generate(Config.DEFAULT_SEED))
	check(", ".join(main.prompt_for(p)).contains("던전으로"), "host loss: with the map received, the prompt offers the way down (%s)"
		% ", ".join(main.prompt_for(p)))
	main.pick_up()
	await _physics(2)
	check(main.current_map == Config.MAP_DUNGEON and p.data == dungeon.data, "host loss: with the map received, F goes down")
	var exit: Rect2i = DungeonGen.exit_rect(dungeon.data)
	p.teleport(Vector2((exit.position.x - 1) * Config.TILE + Config.TILE / 2.0, dungeon.arrival_point().y))
	p.inventory.clear()
	p.inventory.add(&"pickaxe", 1)  # slot 0
	p.inventory.add(&"torch", 2)  # slot 1
	p.inventory.select(0)
	var owner: Vector2i = Vector2i(exit.position.x - 1, exit.position.y - 1)
	check(Walls.is_face(dungeon.data, owner + Vector2i(0, 1)) and Walls.hardness(dungeon.data, owner) == Config.HARDNESS_ROCK,
		"host loss: the rock beside the stairs is breakable")
	Input.action_press(&"use_item")
	await _physics(Mining.impact_tick() + 4)
	Input.action_release(&"use_item")
	await _physics(Config.ACTION_FRAME_TICKS * RigData.frame_count(RigData.Anim.PICKAXE))
	check_eq(Walls.hits_at(dungeon.data, owner), Config.MINING_POWER_COMMON, "host loss: the swing mines the rock beside the stairs")
	p.inventory.select(1)
	p.test_aim = Vector2(0, 16)
	await _physics(1)
	var spot: Vector2i = p.aim_cell
	Input.action_press(&"use_item")
	await _physics(2)
	Input.action_release(&"use_item")
	await _physics(1)
	check_eq(dungeon.data.get_value(WorldData.Layer.PLACEABLE, spot), WorldData.PLACEABLE_TORCH, "host loss: a click places a torch")


## M3b: a session host takes a member down the entrance (TRAVEL) and back up the stairs; a PICKUP on
## the entrance is no travel ("a way to another map").
func _check_session_travel() -> void:
	var surface: GameWorld = _world_node(Config.MAP_SURFACE)
	var dungeon: GameWorld = _world_node(Config.MAP_DUNGEON)
	var s: NetSession = NetSession.new()
	s.name = &"TestNet"
	add_node(s)
	s.world = surface
	s.worlds = {Config.MAP_SURFACE: surface, Config.MAP_DUNGEON: dungeon}
	s.options = CliOptions.new()
	s.role = NetSession.Role.HOST
	var host: SessionHost = SessionHost.new(s)
	s.host = host
	var e: Rect2i = SurfaceGen.entrance_rect(surface.data)
	var m: NetMember = s.add_member(1, 7, "miner", DungeonGen.arrival_below(e), RigData.Dir.NORTH)
	m.gate = InputGate.new()
	var pick: NetProtocol.InputFrame = NetProtocol.InputFrame.new(1, Vector2i.ZERO)
	pick.op = NetProtocol.Op.PICKUP
	pick.cell = e.position
	host.run_frame(m, pick)
	check_eq(m.ops_refused.get(WorldItems.WHY_PORTAL, 0), 1, "a PICKUP on the entrance is no travel (%s)" % m.ops_refused)
	var down: NetProtocol.InputFrame = NetProtocol.InputFrame.new(2, Vector2i.ZERO)
	down.op = NetProtocol.Op.TRAVEL
	down.cell = e.position
	host.run_frame(m, down)
	check(m.map_id == Config.MAP_DUNGEON and m.player.data == dungeon.data and m.player.get_parent() == dungeon.entities
		and m.player.sim_position == dungeon.arrival_point(), "TRAVEL on the entrance: the member is at the dungeon's arrival point")
	check(host.streams.has(7) and host.streams[7].entry and host.streams[7].map == Config.MAP_DUNGEON,
		"and its client is being sent the dungeon")
	host.streams.clear()
	for t: int in Config.NET_OP_INTERVAL_TICKS:
		m.refill_ops()
	var up: NetProtocol.InputFrame = NetProtocol.InputFrame.new(3, Vector2i.ZERO)
	up.op = NetProtocol.Op.TRAVEL
	up.map = Config.MAP_DUNGEON
	up.cell = DungeonGen.exit_rect(dungeon.data).position
	host.run_frame(m, up)
	check(m.map_id == Config.MAP_SURFACE and m.player.sim_position == surface.arrival_point(), "TRAVEL on the stairs: back south of the entrance")
	check_eq(s.edit_log.size() + s.log_for(Config.MAP_DUNGEON).size(), 0, "travelling edits no map")


func _world_node(map: int) -> GameWorld:
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	w.auto_generate = false
	w.free_camera = false
	w.map_id = map
	add_node(w)
	w.generate(Config.DEFAULT_SEED)
	return w


static func _due(queue: Array[Array]) -> int:
	var t: int = queue[0][0]
	return t


func _physics(n: int) -> void:
	for i: int in n:
		await tree.physics_frame


static func _press(action: StringName) -> void:
	var ev: InputEventAction = InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	var up: InputEventAction = InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()  # now, not at the next frame: after a slow one several physics ticks run before that
