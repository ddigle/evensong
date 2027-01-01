extends "res://tests/base_test.gd"
## Weather3D in a picture of whole dots: more and thinner rain, fog that thickens down whoever stands in it; every other look has what it had. (How it looks is asked
## of a window.)


func run() -> Array[String]:
	var was: MapCam = MapCam.now
	for cam: MapCam in [MapCam.OLD, MapCam.MA] as Array[MapCam]:
		MapCam.use(cam)
		var w: Weather3D = Weather3D.new()
		add_node(w)
		var fine: bool = cam.dotted
		check_eq(w.streaks.multimesh.instance_count, Weather3D.STREAKS_FINE if fine else Weather3D.STREAKS, "dotted %s: the streaks" % fine)
		for i: int in w.sheets.size():
			var look: ShaderMaterial = w.sheets[i].material_override
			check_eq(look.shader.resource_path.get_file(), "fog_dots.gdshader" if fine else "fog.gdshader", "dotted %s: sheet %d" % [fine, i])
			var lies: Variant = look.get_shader_parameter(&"lies")
			check_eq(lies, Weather3D.SHEETS[i] if fine else null, "dotted %s: sheet %d knows how high it lies" % [fine, i])
	MapCam.use(MapCam.MA)
	_check_numbers()
	_check_wade()
	MapCam.use(was)
	return failures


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
