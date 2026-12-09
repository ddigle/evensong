extends SceneTree
## The dungeon 2 tiles on a real CaveView with the corrupted kinds, without and with the dungeon dark. A picture check only: nothing in
## the game loads it. Needs a window; the command is in ../prompts.md.

const D: String = "res://art/fable/dungeon2/"
const E: String = "res://art/fable/corrupted/"

var out_dir: String = ""
var ents: Node2D


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _tile_set() -> TileSet:
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(16, 16)
	for layer: Array in [["corners", TYPE_PACKED_BYTE_ARRAY], ["name", TYPE_STRING], ["context", TYPE_PACKED_BYTE_ARRAY]]:
		ts.add_custom_data_layer()
		ts.set_custom_data_layer_name(ts.get_custom_data_layers_count() - 1, str(layer[0]))
		var lt: Variant.Type = layer[1]
		ts.set_custom_data_layer_type(ts.get_custom_data_layers_count() - 1, lt)
	var m: Dictionary[String, int] = {"lower": Walls.V_FLOOR, "upper": Walls.V_WALL, "transition": Walls.V_FACE}
	var src: TileSetAtlasSource = TilesetBuilder._new_atlas(ts, 0, load(D + "tiles_dungeon2_f01.png") as Texture2D, "a")
	for info: TilesetBuilder.WangTileInfo in TilesetBuilder.read_pixellab(D + "tiles_dungeon2_f01.json", m):
		var c: Vector2i = info.rect.position / 16
		src.create_tile(c)
		var td: TileData = src.get_tile_data(c, 0)
		td.set_custom_data("corners", info.corners)
		td.set_custom_data("name", info.name)
		td.set_custom_data("context", info.context)
	var vs: TileSetAtlasSource = TilesetBuilder._new_atlas(ts, 10, load(D + "tiles_dungeon2_f01_var.png") as Texture2D, "b")
	for i: int in 5:
		vs.create_tile(Vector2i(i, 0))
		var v: int = TilesetBuilder.DUNGEON_VARIANT_CORNERS[i]
		var td: TileData = vs.get_tile_data(Vector2i(i, 0), 0)
		td.set_custom_data("corners", PackedByteArray([v, v, v, v]))
		td.set_custom_data("name", "v%d" % i)
		td.set_custom_data("context", PackedByteArray([255, 255, 255, 255]))
		td.probability = Config.VARIANT_WEIGHT
	return ts


func _spr(parent: Node, path: String, region: Rect2, at: Vector2, flip: bool = false, mask: int = 2) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.texture = load(path)
	s.region_enabled = true
	s.region_rect = region
	s.centered = false
	s.position = at
	s.flip_h = flip
	s.light_mask = mask
	parent.add_child(s)
	return s


## kind, anim, row, column at the feet point.
func _mob(kind: String, anim: String, row: int, col: int, feet: Vector2, flip: bool = false, elite: bool = false) -> void:
	var cell: int = 64 if anim == "attack" else 32
	var off: Vector2 = -Vector2(16, 32) - Vector2.ONE * (cell - 32) / 2.0
	_spr(ents, E + "%s_f01_%s%s.png" % [kind, anim, "_elite" if elite else ""], Rect2(col * cell, row * cell, cell, cell), feet + off, flip)


func _patch(view: Node, cells: Dictionary) -> void:
	var m: Dictionary[String, int] = {"lower": 1, "upper": 0}
	var by: Dictionary[int, Vector2i] = {}
	for info: TilesetBuilder.WangTileInfo in TilesetBuilder.read_pixellab(D + "tiles_corrupt_f01.json", m):
		by[info.corners[0] | info.corners[1] << 1 | info.corners[2] << 2 | info.corners[3] << 3] = info.rect.position
	var seen: Dictionary[Vector2i, bool] = {}
	for c: Vector2i in cells:
		for d: Vector2i in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
			seen[c + d] = true
	for d: Vector2i in seen:
		var k: int = int(cells.has(d)) | int(cells.has(d + Vector2i(1, 0))) << 1 | int(cells.has(d + Vector2i(0, 1))) << 2 | int(cells.has(d + Vector2i(1, 1))) << 3
		_spr(view, D + "tiles_corrupt_f01_overlay.png", Rect2(by[k], Vector2(16, 16)), Vector2(d * 16) + Vector2(8, 8), false, 1)


func _shot(name: String) -> void:
	for i: int in 4:
		await process_frame
	var img: Image = root.get_texture().get_image()
	img.save_png(out_dir.path_join(name))
	print("SHOT ", name, " ", img.get_size())


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1440, 810))
	root.content_scale_size = Vector2i(480, 270)
	for i: int in 3:
		await process_frame
	var built: Array = DungeonGen.build(1)
	var data: WorldData = built[0]
	var layout: DungeonGen.Layout = built[1]
	var best: Rect2i = layout.rooms[0]
	for r: Rect2i in layout.rooms:
		if r.get_area() > best.get_area():
			best = r
	var holder: Node2D = Node2D.new()
	root.add_child(holder)
	var view: CaveView = CaveView.new()
	holder.add_child(view)
	view.setup(data, CaveTable.from_tile_set(_tile_set()))
	var v: Dictionary[String, int] = view.verify()
	print("verify ", v, " room ", best)
	var i: int = 0
	for c: Vector2i in view.ores:
		view.ores[c].texture = load(D + "tiles_ore_silver_%s_f01.png" % ("a" if i % 2 == 0 else "b"))
		i += 1
	var o: Vector2 = Vector2(best.position * 16)
	var cells: Dictionary = {}
	for p: Vector2i in [Vector2i(1, 2), Vector2i(2, 2), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(2, 4), Vector2i(3, 4)]:
		cells[best.position + p] = true
	_patch(view, cells)
	_spr(view, E + "vfx/pool_f01.png", Rect2(0, 0, 48, 44), o + Vector2(116, 10), false, 1)
	ents = Node2D.new()
	holder.add_child(ents)
	_mob("root", "idle", 0, 0, o + Vector2(48, 66))
	_mob("root", "attack", 1, 5, o + Vector2(20, 100))
	_spr(ents, E + "vfx/spit_f01.png", Rect2(0, 0, 24, 16), o + Vector2(52, 76))
	_mob("hound", "walk", 1, 0, o + Vector2(90, 110))
	_mob("hound", "walk", 1, 3, o + Vector2(84, 128), true)
	_mob("hound", "walk", 0, 1, o + Vector2(112, 92))
	_mob("hound", "walk", 2, 1, o + Vector2(120, 134))
	_mob("bloated", "walk", 0, 1, o + Vector2(104, 62))
	_mob("bloated", "attack", 0, 4, o + Vector2(150, 70))
	_mob("bloated", "walk", 1, 0, o + Vector2(30, 48), true, true)
	_mob("hound", "idle", 1, 0, o + Vector2(154, 122), false, true)
	_spr(ents, "res://art/fable/body_f01_idle.png", Rect2(0, 0, 32, 32), o + Vector2(140, 100) - Vector2(16, 32))
	_spr(ents, "res://art/enemies/heretic_knife_f01_idle.png", Rect2(0, 0, 32, 32), o + Vector2(60, 130) - Vector2(16, 32))
	var cam: Camera2D = Camera2D.new()
	cam.position = (Vector2(best.get_center() * 16) + Vector2(0, 0)).round()
	holder.add_child(cam)
	cam.make_current()
	await _shot("d2_lit_off.png")
	var dark: CanvasModulate = CanvasModulate.new()
	dark.color = Config.DUNGEON_DARK_COLOR
	holder.add_child(dark)
	holder.add_child(TorchLight.make(96, 1.0, o + Vector2(140, 92)))
	holder.add_child(TorchLight.make(64, 0.9, o + Vector2(40, 40)))
	await _shot("d2_dark.png")
	quit()
