extends "res://tests/base_test.gd"
## Perf (view only): the baked glow sheets (HereticArt.GLOW_DIR, written by tools/bake_glows.gd) in place of building them on the frame a kind
## first shows. Every sheet the game glows (HereticArt.glow_pairs) has its baked sheet, the game draws it, and it holds exactly what the rule
## (HereticArt.glow_image: the sheet's pixels where its mask is at least GLOW_MIN_ALPHA opaque) makes from that sheet and mask now, so a
## redrawn sprite or mask cannot leave a stale glow; no baked sheet is left without its sheet.

const REBAKE: String = "rebake: --import, then --script res://tools/bake_glows.gd, then --import (README 다시 만드는 파일)"


func run() -> Array[String]:
	_check_rule()
	_check_baked()
	return failures


## The rule on a small picture: a mask pixel of alpha 128 and up glows (127 does not; the mask's colour does not count), the sheet's pixel
## as it is (its alpha too); everything else clear; the sheet's size.
func _check_rule() -> void:
	var sheet: Image = Image.create_empty(5, 2, false, Image.FORMAT_RGBA8)
	var mask: Image = Image.create_empty(5, 2, false, Image.FORMAT_RGBA8)
	var px: Array[Color] = [Color8(10, 20, 30), Color8(40, 50, 60, 200), Color8(70, 80, 90), Color8(1, 2, 3, 0), Color8(9, 9, 9)]
	var em: Array[Color] = [Color8(255, 255, 255, 128), Color8(0, 0, 0, 255), Color8(255, 255, 255, 127), Color8(255, 255, 255), Color8(0, 0, 0, 0)]
	for x: int in 5:
		sheet.set_pixel(x, 0, px[x])
		sheet.set_pixel(x, 1, px[x])
		mask.set_pixel(x, 0, em[x])
	var g: Image = HereticArt.glow_image(sheet, mask)
	check_eq(g.get_size(), sheet.get_size(), "the rule: the sheet's size")
	for x: int in 5:
		var lit: bool = em[x].a8 >= HereticArt.GLOW_MIN_ALPHA
		check_eq(g.get_pixel(x, 0), px[x] if lit else Color(0, 0, 0, 0), "the rule: mask alpha %d" % em[x].a8)
		check_eq(g.get_pixel(x, 1), Color(0, 0, 0, 0), "the rule: no mask, no glow (%d)" % x)
	check_eq(HereticArt.GLOW_MIN_ALPHA, BossView.GLOW_MIN_ALPHA, "the boss's rule")


func _check_baked() -> void:
	var pairs: Array[PackedStringArray] = HereticArt.glow_pairs()
	var mask_of: Dictionary[String, String] = {}
	var baked: Dictionary[String, String] = {}
	var stale: PackedStringArray = []
	var missing: PackedStringArray = []
	for pair: PackedStringArray in pairs:
		var path: String = HereticArt.baked_glow(pair[0])
		var mask_before: String = mask_of.get(pair[0], pair[1])
		check(mask_before == pair[1], "%s: one mask (%s, %s)" % [pair[0], mask_before, pair[1]])
		mask_of[pair[0]] = pair[1]
		var sheet_before: String = baked.get(path, pair[0])
		check(sheet_before == pair[0], "%s: the glow of one sheet (%s, %s)" % [path, sheet_before, pair[0]])
		baked[path] = pair[0]
		if not ResourceLoader.exists(path):
			missing.append(path.get_file())
			continue
		var want: Image = HereticArt.make_glow(pair[0], pair[1])
		var got: Image = LightGen.to_rgba8((load(path) as Texture2D).get_image())
		if got.get_size() != want.get_size() or got.get_data() != want.get_data():
			stale.append(path.get_file())
		var shown: Texture2D = HereticArt.glow(pair[0], pair[1])
		check(shown != null and shown.resource_path == path, "the game draws %s for %s" % [path.get_file(), pair[0]])
	check(missing.is_empty(), "sheets without a baked glow (%s): %s" % [REBAKE, ", ".join(missing)])
	check(stale.is_empty(), "baked glows that no longer match their sheet and mask (%s): %s" % [REBAKE, ", ".join(stale)])
	var orphans: PackedStringArray = []
	for name: String in DirAccess.get_files_at(HereticArt.GLOW_DIR):
		if name.ends_with(".png") and not baked.has(HereticArt.GLOW_DIR + name):
			orphans.append(name)
	check(orphans.is_empty(), "baked glows no sheet has (%s): %s" % [REBAKE, ", ".join(orphans)])
	check(pairs.size() >= 58, "every glowing sheet is listed (%d)" % pairs.size())
	note("%d glow sheets baked" % pairs.size())
