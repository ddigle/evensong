extends "res://tests/base_test.gd"
## View only: the edge of the corrupted land in the turned look (GroundView.run_wild, wild_edge.gdshader): what the shader is told of the land, that it follows what is
## cleansed and taken, and that no other look has it. What it draws is seen in a window alone.

const SIDE: Vector2i = Vector2i(40, 36)  # more than a chunk
const BAD: Array[Vector2i] = [Vector2i(0, 0), Vector2i(5, 5), Vector2i(6, 6), Vector2i(20, 20), Vector2i(21, 20), Vector2i(39, 35)]
const FIELD: Vector2i = Vector2i(30, 8)
const SHADER: String = "res://world/wild_edge.gdshader"


func run() -> Array[String]:
	await _check_land()
	await _check_paved()
	await _check_tilled()
	var kind: int = Village.new_kind
	Village.new_kind = Village.Kind.RIVER  # the turned look is that land's alone
	await _check_looks()
	Village.new_kind = kind
	return failures


## The floor pieces: what the floors' shaders are told of them (BuildView.run_paved).
func _check_paved() -> void:
	var d: WorldData = WorldData.new(SIDE)
	d.set_value(WorldData.Layer.FLOOR_PIECE, Vector2i(3, 3), WorldData.FLOOR_PIECE_STONE)
	d.set_value(WorldData.Layer.FLOOR_PIECE, Vector2i(4, 3), WorldData.FLOOR_PIECE_STONE)
	var view: BuildView = add_node(BuildView.new()) as BuildView
	view.run_paved(true)
	check(view.paved == null, "nothing built yet")
	view.setup(d)
	check(view.paved == null and view._floors.material == null, "every floor piece as it is drawn till it is asked for")
	view.run_paved(true)
	check(view.paved != null and view._floors.material != null and view._walls.material == null, "the floors alone are left to another")
	for n: Node in view._floors.get_children():
		check((n as CanvasItem).use_parent_material, "%s goes by it" % n.name)
	for n: Node in view._walls.get_children():
		check(not (n as CanvasItem).use_parent_material, "%s does not" % n.name)
	_check_pieces(view, d, 2, "at first")
	var given: ImageTexture = view.paved
	d.set_value(WorldData.Layer.FLOOR_PIECE, Vector2i(3, 4), WorldData.FLOOR_PIECE_STONE)
	view.update_cell(Vector2i(3, 4))
	d.set_value(WorldData.Layer.WALL, Vector2i(4, 1), Walls.pack(Walls.KIND_STONE, 0))
	view.update_cell(Vector2i(4, 1))
	check(view._paved_due, "sent once, at the end of the frame")
	await await_frames(2)
	check(not view._paved_due and view.paved == given, "it was, into the picture the floors have")
	_check_pieces(view, d, 3, "after that")
	var all: PackedByteArray = view._paved.duplicate()
	view._pave_all()
	check(view._paved == all, "what an edit changed is all there is to change")
	d.set_value(WorldData.Layer.WALL, Vector2i(4, 1), Walls.pack(Walls.KIND_DOOR, 0))
	view.update_cell(Vector2i(4, 1))
	d.set_value(WorldData.Layer.FLOOR_PIECE, Vector2i(3, 4), WorldData.FLOOR_PIECE_NONE)
	view.update_cell(Vector2i(3, 4))
	d.set_value(WorldData.Layer.FLOOR_PIECE, Vector2i(0, 0), WorldData.FLOOR_PIECE_STONE)
	view.update_cell(Vector2i.ZERO)
	await await_frames(2)
	_check_pieces(view, d, 3, "one taken up, one laid in the corner")
	all = view._paved.duplicate()
	view._pave_all()
	check(view._paved == all, "and so with those")
	view.update_cell(Vector2i(8, 8))
	check(not view._paved_due, "nothing is sent of what changes no floor")
	view.setup(WorldData.new(SIDE / 2))
	check(view.paved == given and given.get_size() == Vector2(SIDE / 2), "another land's are told the same way")
	view.run_paved(false)
	check(view.paved == null and view._floors.material == null, "and it is taken off again")
	# the shader's own numbers
	var code: String = FileAccess.get_file_as_string("res://view3d/ash.gdshaderinc")
	check(code.contains("SLABS_AT = ivec2(0, %d)" % (BuildView.FLOORS_Y * 4)) and BuildView.FLOOR_PHASES == Vector2i(4, 4), "where in the sheet they are, and after how many tiles they come round")
	check(code.contains("ivec2(piece - 1, (c.x & 3) + (c.y & 3) * 4)") and BuildView.floor_rect(d, Vector2i(3, 3)).size == Vector2i(Config.TILE, Config.TILE), "which of them a tile has")
	var mark: String = FileAccess.get_file_as_string("res://world/paved_flat.gdshader")
	check(mark.contains("vec4(ASH_FLAT * ASH_SHARE, ASH_SHARE)") and mark.contains("blend_disabled"), "the mark is the corrupted land's, whatever lies under it")
	view.queue_free()


func _check_pieces(view: BuildView, d: WorldData, many: int, when: String) -> void:
	var told: PackedByteArray = view._paved
	var n: int = 0
	for y: int in SIDE.y:
		for x: int in SIDE.x:
			var c: Vector2i = Vector2i(x, y)
			var is_now: int = told[y * SIDE.x + x]
			n += int(is_now > 0)
			if d.has_floor_piece(c):
				check_eq((is_now - 1) * Config.TILE, BuildView.floor_rect(d, c).position.x, "%s: the sides of %s" % [when, c])
	check_eq(n, many, "%s: no other tile" % when)


func _check_land() -> void:
	var d: WorldData = WorldData.new(SIDE)
	for c: Vector2i in BAD:
		d.set_terrain(c, Terrain.ASH)
	d.set_terrain(FIELD, Terrain.SOIL)
	var view: GroundView = add_node(GroundView.new()) as GroundView
	view.run_wild(true)
	check(view.wild == null, "no land yet")
	view.setup(d)
	var plain: String = view.view_hash()
	check(view.wild == null and _worn(view) == 0, "as the tiles are till it is asked for")
	view.run_wild(true)
	check(view.wild != null and _worn(view) == view.chunk_count() and view.chunk_count() > 1, "all of the ground wears it (%d of %d)" % [_worn(view), view.chunk_count()])
	check_eq(view.view_hash(), plain, "the tiles stay under it")
	_check_told(view, d, "at first")
	check(view.set_terrain(Vector2i(12, 12), Terrain.ASH).size() == 4 and view.set_terrain(BAD[1], Terrain.GRASS).size() == 4, "one taken, one cleansed")
	check(view._land_due, "sent once, at the end of the frame")
	await await_frames(2)
	check(not view._land_due, "it was")
	_check_told(view, d, "after that")
	view.setup(d)
	check(view.wild != null and _worn(view) == view.chunk_count(), "another land is drawn so too")
	_check_told(view, d, "of the other land")
	view.run_wild(false)
	check(view.wild == null and _worn(view) == 0, "and it is taken off again")
	# as far as it wanders is less than the shader is told of round each tile (half a tile, less the px of the lip)
	var code: String = (load(SHADER) as Shader).code
	var said: PackedStringArray = code.get_slice("WANDER = vec2(", 1).get_slice(")", 0).split(",")
	check(said.size() == 2 and said[0].to_float() + said[1].to_float() < 7.0, "it wanders %s px" % ", ".join(said))
	# where it is all corrupted there is one colour, and a little less than all of it: by that the floors know where to put the land's own dots
	var flat: String = FileAccess.get_file_as_string("res://world/ash_flat.gdshaderinc")
	var share: float = flat.get_slice("ASH_SHARE = ", 1).get_slice(";", 0).to_float()
	check(share > 0.95 and share < 0.97, "no mark that glows (0.9), and not whole (%s)" % share)
	check(code.count("ASH_SHARE)") == 3, "by an edge, deep in it, and where a field is tilled")
	var dots: Texture2D = load(Flat3D.ASH_DOTS) as Texture2D
	check(Vector2(dots.get_size()) == Vector2(TilesetBuilder.MACRO_TILES * Config.TILE, TilesetBuilder.MACRO_TILES * Config.TILE) * Vector2(4.0, 2.0),
		"as much of the land as the tiles' painting holds (%s)" % dots.get_size())
	# the meadow is not in the flat picture at all: the floor has its dots, as many, and as light as what every other look has (what grows on it is one picture for both)
	check(not code.contains("sampler2D meadow") and code.count("COLOR = vec4(vec3(0.0), LIP") == 2, "the meadow is left out of the picture, but for the shade at its edges")
	var meadow: Texture2D = load(Flat3D.MEADOW_DOTS) as Texture2D
	check_eq(meadow.get_size(), dots.get_size(), "a dot of the meadow is as large as one of the corrupted land")
	var off: Vector3 = _mean(meadow) - _mean(load(TilesetBuilder.MACRO_PATH) as Texture2D)
	check(off.abs()[off.abs().max_axis_index()] < 0.05, "the two meadows are as light as each other (%s)" % off)
	view.queue_free()


func _mean(of: Texture2D) -> Vector3:
	var img: Image = of.get_image()
	img.decompress()
	var all: Vector3 = Vector3.ZERO
	var n: int = 0
	for y: int in range(0, img.get_height(), 7):
		for x: int in range(0, img.get_width(), 7):
			var c: Color = img.get_pixel(x, y)
			all += Vector3(c.r, c.g, c.b)
			n += 1
	return all / n


## Tilled soil: what the floors' shaders are told of it (FieldView.run_fine), and that it follows the hoe and the can.
func _check_tilled() -> void:
	var d: WorldData = WorldData.new(SIDE)
	var wet: int = Farming.Field.new(0, 0, true).value()
	for c: Vector2i in [Vector2i(3, 3), Vector2i(4, 3), FIELD]:
		d.set_terrain(c, Terrain.SOIL)
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(4, 3), wet)
	var ground: GroundView = add_node(GroundView.new()) as GroundView
	ground.setup(d)
	var onto: Node2D = add_node(Node2D.new()) as Node2D
	var view: FieldView = add_node(FieldView.new()) as FieldView
	view.run_fine(true)
	check(view.tilled == null, "no fields yet")
	view.setup(d, ground, onto)
	check(view.tilled == null and view.wet[Vector2i(4, 3)].visible, "the soil as its tiles have it till it is asked for")
	view.run_fine(true)
	check_eq(_told(view), {Vector2i(3, 3): 1, Vector2i(4, 3): 2, FIELD: 1} as Dictionary[Vector2i, int], "tilled, and watered")
	check(not view.wet[Vector2i(4, 3)].visible, "the watered tile's own picture is not shown")
	var given: ImageTexture = view.tilled
	ground.set_terrain(Vector2i(3, 4), Terrain.SOIL)
	view.update_floor(Vector2i(3, 4))
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(3, 4), wet)
	view.update_cell(Vector2i(3, 4))
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(4, 3), 0)
	view.update_cell(Vector2i(4, 3))
	check(view._tilled_due and not view.wet[Vector2i(3, 4)].visible, "sent once, at the end of the frame")
	await await_frames(2)
	check(not view._tilled_due and view.tilled == given, "it was, into the picture the floors have")
	check_eq(_told(view), {Vector2i(3, 3): 1, Vector2i(4, 3): 1, FIELD: 1, Vector2i(3, 4): 2} as Dictionary[Vector2i, int], "one tilled and watered, one dry again")
	check_eq(view.verify()["mismatches"], 0, "the tiles' own pictures are kept as well")
	var large: WorldData = WorldData.new(SIDE * 2)
	large.set_value(WorldData.Layer.VEGETATION, SIDE * 2 - Vector2i.ONE, wet)
	view.setup(large, ground, onto)
	check(given.get_size() == Vector2(SIDE * 2), "a larger land than before")
	view.setup(WorldData.new(SIDE / 2), ground, onto)
	check(view.tilled == given and given.get_size() == Vector2(SIDE / 2) and _told(view).is_empty(), "another land's are told the same way")
	view.setup(d, ground, onto)
	view.run_fine(false)
	check(view.tilled == null and view.wet[Vector2i(3, 4)].visible and view.wet[Vector2i(3, 4)].material == null, "and it is taken off again")
	var dots: Texture2D = load(Flat3D.SOIL_DOTS) as Texture2D
	check(dots.get_width() * 2 == dots.get_height() and dots.get_width() % (Config.TILE * 4) == 0, "dry tiles over as many watered ones, 64 dots each (%s)" % dots.get_size())
	for n: Node in [view, ground, onto] as Array[Node]:
		n.queue_free()


## The garden that is painted in the village's land: meadow to who draws the ground, no soil to the floors, and a shade where it is watered.
func _check_garden(world: GameWorld) -> void:
	var soil: Array[Vector2i] = []
	for y: int in world.data.size.y:
		for x: int in world.data.size.x:
			if VillageFloor.paints(world.data, Vector2i(x, y)) and world.data.terrain_at(Vector2i(x, y)) == Terrain.SOIL:
				soil.append(Vector2i(x, y))
	check(not soil.is_empty(), "the village has its garden")
	if soil.is_empty():
		return
	var c: Vector2i = soil[0]
	world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, Farming.Field.new(0, 0, true).value()))
	var at: int = c.y * world.data.size.x + c.x
	check_eq(world.ground._land[at * 2], 0, "the ground is told of no field there")
	check_eq(world.fields._tilled[at], 0, "nor are the floors, watered or not")
	check(world.fields.wet[c].visible and world.fields.wet[c].material == FieldView._shade and FieldView._shade != null, "it is only darker")


## Where rain may stand in the village: on its lawns and ways, not on the paving, the planks, a slope, beside the water or where a house is to rise.
func _check_bars(d: WorldData) -> void:
	var l: Village.Layout = Village.layout_of(d)
	var map: Image = Puddles.bars(d)
	check_eq(map.get_size(), l.size, "a texel a cell")
	var free: int = 0
	var wrong: Array[Vector2i] = []
	for y: int in l.size.y:
		for x: int in l.size.x:
			var c: Vector2i = Vector2i(x, y)
			if map.get_pixel(x, y).r < 0.5:
				free += 1
				if l.trodden.has(c) or l.plot_at.has(c) or l.soil.has(c) or l.solid_at.has(c):
					wrong.append(c)
	check(wrong.is_empty(), "none stands at %s" % [wrong.slice(0, 5)])
	check_between(free, 600.0, 1400.0, "but on the open ground")
	check(map.get_pixelv(Vector2i(12, 23)).r < 0.5 and map.get_pixelv(Vector2i(10, 16)).r > 0.5, "on the lawn by the cottage, not on the way up the hill")
	check(map.get_pixel(0, 26).b < 0.01 and map.get_pixel(20, 20).b > 0.99, "at its edge its puddles are the open land's")
	# And how the safe zone's end is shown there (laid.gdshader): a film on what is paved, which over the garden's furrows was all there was to see.
	check(l.trodden.keys().all(func(c: Vector2i) -> bool: return map.get_pixelv(c).a > 0.99), "the paving and the planks are known for that")
	check(not l.soil.is_empty() and l.soil.all(func(c: Vector2i) -> bool: return map.get_pixelv(c).a < 0.01), "the garden is none of them")
	check(Puddles.bars(WorldData.new(Vector2i(8, 8))) == null, "no village, no map")
	var rim: String = FileAccess.get_file_as_string("res://view3d/town/zone_rim.gdshaderinc")
	check("smoothstep(0.04, 0.27, zone.w)" in rim and Config.ALTAR_LIGHT_DAY_ENERGY * View3D.ZONE_GAIN * 0.35 < 0.04, "by day that end is as faint as it was")
	# A step asks as the picture does: in the wide one by the cottage, and never where the map bars it round about.
	check(Puddles.stands(d, Vector2(45.6, 49.0) * Config.TILE, 1.0, map), "in the wide puddle by the cottage")
	var wet: int = 0
	var all: int = 0
	var barred: int = 0
	for y: int in range(1, l.size.y - 1):
		for x: int in range(1, l.size.x - 1):
			all += 1
			if not Puddles.stands(d, (Vector2(Village.origin_of(d) + Vector2i(x, y)) + Vector2(0.5, 0.5)) * Config.TILE, 1.0, map):
				continue
			wet += 1
			var b: Color = map.get_pixel(x, y)
			if b.r > 0.5 and b.g > 0.7:
				barred += 1
	check_between(float(wet) / all, 0.004, 0.06, "a few of the village's cells stand in water")
	check_eq(barred, 0, "none of those with no open ground about them")


static func _told(view: FieldView) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	for i: int in view._tilled.size():
		if view._tilled[i] != 0:
			out[Vector2i(i % view.data.size.x, i / view.data.size.x)] = view._tilled[i]
	return out


## Every tile's terrain, and an edge wherever one is near.
func _check_told(view: GroundView, d: WorldData, when: String) -> void:
	var wrong: PackedStringArray = []
	for y: int in SIDE.y:
		for x: int in SIDE.x:
			var c: Vector2i = Vector2i(x, y)
			var is_now: int = d.terrain_at(c)
			var red: int = view._land[(y * SIDE.x + x) * 2]
			if red != (0 if is_now == Terrain.GRASS else 255 if is_now == Terrain.ASH else GroundView.FIELD):
				wrong.append("%s is %d" % [c, red])
			for i: int in 9:
				var by: Vector2i = c + Vector2i(i % 3 - 1, i / 3 - 1)
				if d.in_bounds(by) and d.terrain_at(by) != Terrain.GRASS and view._land[(y * SIDE.x + x) * 2 + 1] != 255:
					wrong.append("%s knows nothing of %s" % [c, by])
	check(wrong.is_empty(), "%s: %s" % [when, ", ".join(wrong.slice(0, 6))])
	check_eq(view._land_is.get_size(), Vector2(SIDE), "%s: a texel a tile" % when)  # what it was given later cannot be read back without a window


static func _worn(view: GroundView) -> int:
	var n: int = 0
	for k: Vector2i in view.chunk_keys():
		n += int(view.chunk_layer(k).material != null and view.chunk_layer(k).material == view.wild)
	return n


## The game: the turned look has it, and leaves nothing behind; the old one has not.
func _check_looks() -> void:
	for look: String in ["ma", "old"] as Array[String]:
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--map=new", "--class=paladin", "--test-no-spawns", "--test-no-creatures", "--look=" + look]))
		add_node(main)
		await await_frames(2)
		var view: View3D = View3D.new(main)
		main.add_child(view)
		await await_frames(4)
		var above: GroundView = main.world.ground
		check((above.wild != null) == (look == "ma"), "--look=%s" % look)
		if view.town == null:
			print("test_ma_edges: the river village's floor is not looked at (its pictures are not here)")
		for m: ShaderMaterial in [view._floor_mat, view.town.laid if view.town != null else null] as Array[ShaderMaterial]:
			if m != null:
				var fine: bool = m.get_shader_parameter(&"ash_fine")
				var its: Texture2D = m.get_shader_parameter(&"ash_dots")
				check(fine == (look == "ma") and (its != null) == fine, "--look=%s: the land's own dots" % look)
				var slabs: Texture2D = m.get_shader_parameter(&"slabs")
				var paved: Texture2D = m.get_shader_parameter(&"paved")
				check((slabs != null) == fine and (paved != null) == fine and paved == main.world.builds.paved, "--look=%s: and the floor pieces'" % look)
				var soil: Texture2D = m.get_shader_parameter(&"soil_dots")
				var tilled: Texture2D = m.get_shader_parameter(&"tilled")
				check((soil != null) == fine and (tilled != null) == fine and tilled == main.world.fields.tilled, "--look=%s: and tilled soil's" % look)
		var bare: bool = view._floor_mat.get_shader_parameter(&"meadow_fine")
		var meadow: Texture2D = view._floor_mat.get_shader_parameter(&"meadow_dots")
		check(bare == (look == "ma") and (meadow != null) == bare, "--look=%s: the open land's meadow, where the flat picture has none" % look)
		for hour: float in [0.5, 1.0] as Array[float]:
			view._set_hour(hour)
			var moon: float = view._floor_mat.get_shader_parameter(&"moon")
			check_between(moon, hour * 2.0 - 1.001, hour * 2.0 - 0.999, "--look=%s: what it makes of the moon's light waits for the night" % look)
		_check_bars(main.world.data)
		if view.town != null:
			check(main.world.village_floor.visible == (look != "ma"), "--look=%s: nothing of the ground is left to cut out of the village's" % look)
			if look == "ma":
				_check_garden(main.world)
		main.travel(Config.MAP_DUNGEON)
		await await_frames(4)
		check(main.current_world().ground != above and (above.wild != null) == (look == "ma"), "--look=%s: it waits above while he is below" % look)
		var below: Variant = view._floor_mat.get_shader_parameter(&"ash_fine") if view._floor_mat != null else null
		check(typeof(below) == TYPE_NIL or str(below) == "false", "--look=%s: no corrupted land in a dungeon's floor" % look)
		var green: Variant = view._floor_mat.get_shader_parameter(&"meadow_fine") if view._floor_mat != null else null
		check(typeof(green) == TYPE_NIL or str(green) == "false", "--look=%s: and no meadow" % look)
		var built: BuildView = main.current_world().builds
		check(built != main.world.builds and built.paved == null and built._floors.material == null, "--look=%s: nor do its floor pieces wait for anybody" % look)
		check((main.world.builds.paved != null) == (look == "ma"), "--look=%s: those above still do" % look)
		main.remove_child(view)
		view.free()
		await await_frames(1)
		check(main.world.builds.paved == null and main.current_world().builds.paved == null, "--look=%s: the floor pieces are drawn as they are again" % look)
		check(main.world.fields.tilled == null and main.world.village_floor.visible, "--look=%s: and the fields" % look)
		check(above.wild == null and main.current_world().ground.wild == null, "--look=%s: over with the view, wherever he is" % look)
		main.get_parent().remove_child(main)
		main.free()
	MapCam.asked = false
	MapCam.use(MapCam.OLD)
