extends SceneTree
## Bakes the glow sheets (HereticArt.glow_pairs: the heretics', the corrupted's, the saint's, the sealed second entrance's) into
## HereticArt.GLOW_DIR, one per sheet (HereticArt.baked_glow): the sheet's pixels where its mask is at least HereticArt.GLOW_MIN_ALPHA opaque
## (HereticArt.make_glow, from the imported sheet and mask, the way the game built them at first sight before: 3-4 ms a big sheet mid-fight).
## After a sheet or a mask changes (tests/test_glow_bake.gd fails until then):
##
##   godot --headless --path game --import
##   godot --headless --path game --script res://tools/bake_glows.gd
##   godot --headless --path game --import
##
## then commit art/glow/ (the PNGs and their .import). A PNG whose pixels are the same is not written again; a new one gets an .import
## with fix_alpha_border off (IMPORT), so the texture the game loads holds exactly the pixels the rule made; a PNG no pair has is removed.
## Prints "EVENSONG_GLOW <path> lit=<px> wrote=<0|1>" per sheet, "EVENSONG_GLOW removed <path>" per removed one; exits 0 when all were written.

## The new PNGs' import settings: the sheets' (art/enemies/*.png.import) with fix_alpha_border off (it would recolour the clear pixels
## next to the lit ones; drawn they are clear either way, but the test compares every byte).
const IMPORT: String = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=false
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=false
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=1
"""


func _initialize() -> void:
	var ok: bool = true
	var dir: String = ProjectSettings.globalize_path(HereticArt.GLOW_DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	var keep: Dictionary[String, bool] = {}
	for pair: PackedStringArray in HereticArt.glow_pairs():
		var path: String = HereticArt.baked_glow(pair[0])
		if keep.has(path):  # two sheets of one name in two folders
			printerr("EVENSONG_GLOW error: %s is the glow of two sheets (%s)" % [path, pair[0]])
			ok = false
			continue
		keep[path] = true
		var img: Image = HereticArt.make_glow(pair[0], pair[1])
		var file: String = ProjectSettings.globalize_path(path)
		var wrote: bool = not _same(file, img)
		if wrote and img.save_png(file) != OK:
			printerr("EVENSONG_GLOW error: could not write %s" % path)
			ok = false
		if not FileAccess.file_exists(file + ".import"):
			var f: FileAccess = FileAccess.open(file + ".import", FileAccess.WRITE)
			f.store_string(IMPORT)
			f.close()
		print("EVENSONG_GLOW %s lit=%d wrote=%d" % [path, _lit(img), int(wrote)])
	for name: String in DirAccess.get_files_at(dir):
		if name.ends_with(".png") and not keep.has(HereticArt.GLOW_DIR + name):
			DirAccess.remove_absolute(dir.path_join(name))
			DirAccess.remove_absolute(dir.path_join(name + ".import"))
			print("EVENSONG_GLOW removed %s" % (HereticArt.GLOW_DIR + name))
	quit(0 if ok else 1)


## PNG `file` holds `img`'s pixels already.
static func _same(file: String, img: Image) -> bool:
	if not FileAccess.file_exists(file):
		return false
	var old: Image = Image.load_from_file(file)
	if old == null:
		return false
	old = LightGen.to_rgba8(old)
	return old.get_size() == img.get_size() and old.get_data() == img.get_data()


static func _lit(img: Image) -> int:
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a8 > 0:
				n += 1
	return n
