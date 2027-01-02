extends "res://tests/base_test.gd"
## Weather3D in a picture of whole dots: more and thinner rain, fog that thickens down whoever stands in it, a wind that is seen by what it bends and drives; every
## other look has what it had. (How it looks is asked of a window.)


func run() -> Array[String]:
	var was: MapCam = MapCam.now
	for cam: MapCam in [MapCam.OLD, MapCam.MA] as Array[MapCam]:
		MapCam.use(cam)
		var w: Weather3D = Weather3D.new()
		add_node(w)
		var fine: bool = cam.dotted
		check_eq(w.streaks.multimesh.instance_count, Weather3D.STREAKS_FINE if fine else Weather3D.STREAKS, "dotted %s: the streaks" % fine)
		check_eq(w.sheets.size(), 1 if fine else Weather3D.SHEETS.size(), "dotted %s: how many lay the fog" % fine)
		for i: int in w.sheets.size():
			var look: ShaderMaterial = w.sheets[i].material_override
			check_eq(look.shader.resource_path.get_file(), "fog_dots.gdshader" if fine else "fog.gdshader", "dotted %s: sheet %d" % [fine, i])
			check(look.render_priority == 0 and w.sheets[i].sorting_offset > -50.0 and w.sheets[i].sorting_offset < 1.0, "dotted %s: after the pools of poison, before the signs" % fine)
		if fine:
			var feet: FootShade3D = FootShade3D.new(false)
			check(feet.sorting_offset + 8.0 < w.sheets[0].sorting_offset and feet.sorting_offset - 8.0 > Pools3D.FIRST, "the shade at the feet: over the pools, under the fog")
			feet.free()
			for file: String in Town3D.FEET + (["ground.gdshader"] as Array[String]):
				var g: MeshInstance3D = MeshInstance3D.new()
				var m: ShaderMaterial = ShaderMaterial.new()
				m.shader = load("res://view3d/town/" + file)
				g.material_override = m
				Town3D._lay_low(g)
				check_eq(g.sorting_offset, 0.0 if file == "ground.gdshader" else FootShade3D.BEFORE_FOG, "%s of the village: under the fog, if it is a shade" % file)
				g.free()
			check(w.sheets[0].custom_aabb.has_point(Vector3.ZERO) and w.sheets[0].custom_aabb.size.x > 100.0, "never out of the picture")
			_check_follow(w)
		_check_wind(w, fine)
	MapCam.use(MapCam.MA)
	_check_numbers()
	_check_wade()
	MapCam.use(was)
	return failures


## It comes with the fog, in its colour, knows how high the land is, and leaves one layer out where the picture has to be cheap.
func _check_follow(w: Weather3D) -> void:
	var air: Weather = Weather.new()
	w.follow(air, Ground3D.new(), Vector3.ZERO, 0.0, 0.1)
	check(not w.sheets[0].visible, "a clear day: none")
	air.fog = 0.8
	w.follow(air, Ground3D.new(), Vector3(5.0, 0.0, 7.0), 0.0, 0.1)
	var look: ShaderMaterial = w.sheets[0].material_override
	check(w.sheets[0].visible, "fog")
	check_eq([look.get_shader_parameter(&"much"), look.get_shader_parameter(&"tone"), look.get_shader_parameter(&"thrifty")], [0.8, Weather3D.FOG, View3D.cheap()], "as much as there is, by day")
	var land: Variant = look.get_shader_parameter(&"land")
	check(typeof(land) == TYPE_OBJECT, "over the land")
	var ground: Ground3D = Ground3D.new()
	var img: Image = w._heights(ground)
	check_eq(Vector2(img.get_size()), w._land_at.size, "a dot of it for a unit")
	var px: Vector2i = img.get_size() / 2
	var there: Vector3 = Vector3(w._land_at.position.x + px.x + 0.5, 0.0, w._land_at.position.y + px.y + 0.5)
	check(absf(img.get_pixelv(px).r - ground.bed(Ground3D.px_of(there))) < 0.001, "as high as the land is there")


## Lines run with it, but for the picture of whole dots: there larger leaves do, and all that grows or burns, in the village as in the fields, bends by the same fronts.
func _check_wind(w: Weather3D, fine: bool) -> void:
	var air: Weather = Weather.new()
	w.follow(air, Ground3D.new(), Vector3.ZERO, 0.0, 0.1)
	check(not w.leaves.emitting and not w.gusts.visible, "dotted %s: a still day" % fine)
	air.wind = 1.0
	w.follow(air, Ground3D.new(), Vector3.ZERO, 0.0, 0.1)
	check(w.leaves.emitting and w.gusts.visible != fine, "dotted %s: a wind: leaves, and lines %s" % [fine, w.gusts.visible])
	check((w.leaves.draw_pass_1 as QuadMesh).material == View3D.bit_look(View3D.Bit.BLOWN) or not fine, "dotted %s: its own leaves" % fine)
	if not fine:
		return
	var large: Image = ShotArt.sheet("bits").get_image().get_region(Rect2i(0, View3D.Bit.BLOWN * 15, 120, 15))
	var small: Image = ShotArt.sheet("bits").get_image().get_region(Rect2i(0, View3D.Bit.LEAF * 15, 120, 15))
	var dots: Array[int] = [0, 0]
	for y: int in 15:
		for x: int in 120:
			dots[0] += int(large.get_pixel(x, y).a > 0.5)
			dots[1] += int(small.get_pixel(x, y).a > 0.5)
	check(dots[0] > dots[1] * 2, "larger than those that fall on a still day (%s)" % [dots])
	for file: String in ["card.gdshader", "solid.gdshaderinc", "town/plants.gdshader", "town/leaf.gdshader", "town/grain.gdshader"] as Array[String]:
		var code: String = FileAccess.get_file_as_string("res://view3d/" + file)
		check(code.contains("gale.gdshaderinc") and code.contains("bent(at.xz, "), "%s bends by the fronts" % file)
	for file: String in ["fine_arrow.gdshaderinc", "town/flame.gdshader"] as Array[String]:
		check(FileAccess.get_file_as_string("res://view3d/" + file).contains("blown = "), "%s: a flame bends too" % file)
	check(FileAccess.get_file_as_string("res://view3d/fine_arrow.gdshaderinc").contains("const float WICK = %.1f;" % (Flames3D.FOOT * MapCam.DOTS_PX)), "and from its wick up")


## Puddles asks with the shaders' own numbers.
func _check_numbers() -> void:
	var water: String = FileAccess.get_file_as_string("res://view3d/puddle.gdshaderinc")
	var laid: String = FileAccess.get_file_as_string("res://view3d/town/laid.gdshader")
	for part: String in ["px / %.1f + vec2(0.31, 0.07)" % Puddles.WIDE.x, "/ %.1f + vec2(0.6, 0.0)" % Puddles.WIDE.y, "TURN = vec2(%s, %s);" % [String.num(Puddles.TURN.x, 4), String.num(Puddles.TURN.y, 4)],
			"FINE = %s;" % Puddles.FINE, "/ %.1f, 0.0).r);" % Puddles.FINE_PX, "CRUMB = %s;" % Puddles.CRUMB, "STANDS = vec2(%s, %s);" % [String.num(Puddles.STANDS.x, 4), String.num(Puddles.STANDS.y, 4)]] as Array[String]:
		check(water.contains(part), "puddle.gdshaderinc has %s" % part)
	check(laid.contains("max(b.r - 0.35, 0.0) + 0.45 * b.g - 0.1 * b.b"), "and laid.gdshader what the village bars")


## A step in standing water throws it up; one beside it, on a laid floor or on dry land does not.
func _check_wade() -> void:
	var d: WorldData = WorldData.new(Vector2i(128, 96))
	var pool: Vector2 = Vector2(112.1, 7.6) * Config.TILE  # the middle of a wide one
	check(Puddles.stands(d, pool, 1.0, null), "rain stands there")
	check(not Puddles.stands(d, pool, 0.0, null) and not Puddles.stands(d, pool, 0.1, null), "not on dry land, nor when the rain begins")
	check(not Puddles.stands(d, pool + Vector2(0.0, 80.0), 1.0, null), "nor five tiles below it")
	var w: Weather3D = Weather3D.new()
	add_node(w)
	var ground: Ground3D = Ground3D.new()
	var rain: Weather = Weather.new()
	rain.damp = 1.0
	w.follow(rain, ground, Vector3.ZERO, 0.0, 0.1)
	check(w.splashes.visible, "the rain is over, its water still splashes")
	w.wade({1: pool - Vector2(12.0, 0.0)}, d, 1.0, null, ground)
	w.wade({1: pool - Vector2(4.0, 0.0)}, d, 1.0, null, ground)
	check_eq(w.waded, Vector2.INF, "half a step")
	w.wade({1: pool + Vector2(4.0, 0.0)}, d, 1.0, null, ground)
	check(w.waded.distance_to(pool + Vector2(4.0 + Weather3D.FOOT_AHEAD, 0.0)) <= Weather3D.FOOT_ASIDE + 0.01, "a step: its foot is a little ahead, to one side")
	w.waded = Vector2.INF
	w.wade({1: pool + Vector2(4.0 - Weather3D.FOOT_LEAP, 0.0)}, d, 1.0, null, ground)
	w.wade({1: pool + Vector2(4.0, 0.0)}, d, 1.0, null, ground)
	check_eq(w.waded, Vector2.INF, "who was put there took no step")
	w.waded = Vector2.INF
	d.layers[WorldData.Layer.FLOOR_PIECE][7 * 128 + 112] = WorldData.FLOOR_PIECE_STONE
	check(not Puddles.stands(d, pool, 1.0, null), "none stands on a laid floor")
	w.wade({}, d, 1.0, null, ground)
	w.wade({1: pool + Vector2(0.0, 80.0)}, d, 1.0, null, ground)
	w.wade({1: pool + Vector2(17.0, 80.0)}, d, 1.0, null, ground)
	check_eq(w.waded, Vector2.INF, "nor beside the water")
