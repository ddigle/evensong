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
	MapCam.use(was)
	return failures
