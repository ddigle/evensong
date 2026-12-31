extends "res://tests/base_test.gd"
## View only: the solids' and the built walls' sheets four times as fine (hd2d-dungeon/src/finer.py) in the turned look, whose picture is of whole dots; the old ones in
## every other.

const TIMES: int = 4
const PAIRS: Dictionary[String, String] = {"res://art/hd2d/props.png": "res://art/hd2d/props_fine.png", "res://art/hd2d/dungeon.png": "res://art/hd2d/dungeon_fine.png",
	"res://art/fable/stations/build_f01.png": "res://art/fable/stations/build_fine_f01.png"}


func run() -> Array[String]:
	for was: String in PAIRS:
		_check_same(was, PAIRS[was])
	for look: MapCam in [MapCam.LAND, MapCam.MA, MapCam.CAVE] as Array[MapCam]:
		MapCam.use(look)
		Solids3D.dress()
		for file: String in ["props", "dungeon", "solids"] as Array[String]:
			var fine: bool = look.dotted and file != "solids"
			var tex: Texture2D = Solids3D.sheet(file)
			check(tex.resource_path == "res://art/hd2d/%s%s.png" % [file, "_fine" if fine else ""], "%s: %s" % [file, tex.resource_path])
			var worn: Texture2D = Solids3D.material(file).get_shader_parameter(&"atlas")
			check_eq(Solids3D.material(file).get_shader_parameter(&"fine"), 4.0 if fine else 1.0, "%s: how many px of it are one" % file)
			check(worn == tex, "%s: what is made already wears it too" % file)
		check((Walls3D.sheet() == BuildView.sheet()) != look.dotted, "the walls' as well")
	MapCam.use(MapCam.OLD)
	Solids3D.dress()
	return failures


## Four times as large, and each dot of a px has the colour of it or of one beside it: the picture is the same, and so is its outline.
func _check_same(was: String, now: String) -> void:
	var a: Image = LightGen.to_rgba8((load(was) as Texture2D).get_image())
	var b: Image = LightGen.to_rgba8((load(now) as Texture2D).get_image())
	if not check_eq(b.get_size(), a.get_size() * TIMES, "%s: its size" % now.get_file()):
		return
	var odd: int = 0
	var other: int = 0
	var cut: int = 0
	for y: int in range(1, a.get_height() - 1):
		for x: int in range((y * 3) % 7 + 1, a.get_width() - 1, 7):
			var own: Color = a.get_pixel(x, y)
			for k: int in 4:
				var c: Color = b.get_pixel(x * TIMES + (k * 5 + x) % TIMES, y * TIMES + k)
				if c == own or c.a8 == 0 and own.a8 == 0:  # what cannot be seen has its neighbours' colours (the import's fix_alpha_border)
					continue
				other += 1
				cut += int(c.a > 0.5) - int(own.a > 0.5)
				var near: bool = c.a8 == 0 and a.get_region(Rect2i(x - 1, y - 1, 3, 3)).detect_alpha() != Image.ALPHA_NONE
				for i: int in 9:
					near = near or c == a.get_pixel(x - 1 + i % 3, y - 1 + i / 3)
				odd += int(not near)
	check(odd == 0, "%s: %d dots of a colour from nowhere" % [now.get_file(), odd])
	check(absi(cut) * 50 < other, "%s: as much of it is there (%d of %d)" % [now.get_file(), cut, other])
	check(other > 100, "%s: it is no mere enlargement (%d)" % [now.get_file(), other])
