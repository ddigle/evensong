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
	check(code.count("ASH_SHARE)") == 3, "by an edge, by a field and deep in it")
	var dots: Texture2D = load(Flat3D.ASH_DOTS) as Texture2D
	check(Vector2(dots.get_size()) == Vector2(TilesetBuilder.MACRO_TILES * Config.TILE, TilesetBuilder.MACRO_TILES * Config.TILE) * Vector2(4.0, 2.0),
		"as much of the land as the tiles' painting holds (%s)" % dots.get_size())
	view.queue_free()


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
		main.travel(Config.MAP_DUNGEON)
		await await_frames(4)
		check(main.current_world().ground != above and (above.wild != null) == (look == "ma"), "--look=%s: it waits above while he is below" % look)
		var below: Variant = view._floor_mat.get_shader_parameter(&"ash_fine") if view._floor_mat != null else null
		check(typeof(below) == TYPE_NIL or str(below) == "false", "--look=%s: no corrupted land in a dungeon's floor" % look)
		var built: BuildView = main.current_world().builds
		check(built != main.world.builds and built.paved == null and built._floors.material == null, "--look=%s: nor do its floor pieces wait for anybody" % look)
		check((main.world.builds.paved != null) == (look == "ma"), "--look=%s: those above still do" % look)
		main.remove_child(view)
		view.free()
		await await_frames(1)
		check(main.world.builds.paved == null and main.current_world().builds.paved == null, "--look=%s: the floor pieces are drawn as they are again" % look)
		check(above.wild == null and main.current_world().ground.wild == null, "--look=%s: over with the view, wherever he is" % look)
		main.get_parent().remove_child(main)
		main.free()
	MapCam.asked = false
	MapCam.use(MapCam.OLD)
