extends SceneTree
## Builds res://world/tilesets/surface.tres, (2-2b) surface_fable.tres and the cliff sets (TilesetBuilder.DUNGEON_FILES: M3a dungeon.tres,
## the new set's dungeon1_fable.tres and dungeon2_fable.tres) from our PNG + JSON (world/tileset_builder.gd), and first (perf [1]) each
## one's packed PNG (TilesetBuilder.pack_atlas -> res://art/tiles/packed/<name>.png) from its parts' PNGs. A TileSet takes its packed
## PNG as imported, so after a picture or layout change: this tool, --import, this tool again (README "다시 만드는 파일"):
##
##   godot --headless --path game --script res://tools/build_tileset.gd
##   godot --headless --path game --import
##   godot --headless --path game --script res://tools/build_tileset.gd
##
## Prints "EVENSONG_TILESET_PACKED <png> written|same size=<w>x<h>" per packed PNG (written only when its pixels changed, so the file
## stays byte for byte) and "EVENSONG_TILESET <path> error=<n> sources=<n> tiles=<n> exact_keys=<n> md5=<hash>" per file, and exits 0
## when all were saved. The output only depends on the inputs, so running it again writes the same files (tests/test_world.gd and
## test_dungeon.gd check the committed files against a fresh build and a fresh pack).


func _initialize() -> void:
	var paths: PackedStringArray = [TilesetBuilder.SURFACE_PATH, TilesetBuilder.SURFACE_FABLE_PATH]
	paths.append_array(PackedStringArray(TilesetBuilder.DUNGEON_FILES.keys()))
	var ok: bool = true
	for path: String in paths:
		ok = _pack(path) and ok
	ok = _save(TilesetBuilder.SURFACE_PATH, TilesetBuilder.build_surface()) and ok
	ok = _save(TilesetBuilder.SURFACE_FABLE_PATH, TilesetBuilder.build_surface(true)) and ok
	for path: String in TilesetBuilder.DUNGEON_FILES:
		ok = _save(path, TilesetBuilder.build_cave(path)) and ok
	quit(0 if ok else 1)


## Perf [1]: writes TileSet `path`'s packed PNG when a fresh pack differs from the file (or there is none).
func _pack(path: String) -> bool:
	var png: String = TilesetBuilder.packed_path(path)
	var atlas: Image = TilesetBuilder.pack_atlas(path)
	if atlas == null:
		print("EVENSONG_TILESET_PACKED %s error=cannot pack" % png)
		return false
	var file: String = ProjectSettings.globalize_path(png)
	var same: bool = false
	if FileAccess.file_exists(png):
		var old: Image = Image.load_from_file(file)
		if old != null:
			old.convert(Image.FORMAT_RGBA8)
			same = old.get_size() == atlas.get_size() and old.get_data() == atlas.get_data()
	var err: Error = OK
	if not same:
		DirAccess.make_dir_recursive_absolute(file.get_base_dir())
		err = atlas.save_png(file)
	print("EVENSONG_TILESET_PACKED %s %s size=%dx%d error=%d" % [png, "same" if same else "written", atlas.get_width(),
		atlas.get_height(), err])
	return err == OK


func _save(path: String, ts: TileSet) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err: Error = ResourceSaver.save(ts, path) if ts != null else ERR_CANT_CREATE
	var cave: bool = TilesetBuilder.DUNGEON_FILES.has(path)
	var table: WangTable = WangTable.from_tile_set(ts) if ts != null and not cave else null
	var exact: int = table.exact_keys if table != null else (CaveTable.from_tile_set(ts).exact_keys if ts != null else 0)
	print("EVENSONG_TILESET %s error=%d sources=%d tiles=%d exact_keys=%d md5=%s" % [
		path, err, ts.get_source_count() if ts != null else 0, TilesetBuilder.count_tiles(ts) if ts != null else 0,
		exact, FileAccess.get_md5(path)])
	return err == OK
