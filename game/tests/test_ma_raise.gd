extends "res://tests/base_test.gd"
## View only: the altar goes up a tier, through a camera of whole dots (Raise3D): the ring and the shaft are the 3D view's, by AltarRaise's own ages and
## distances, and the flat game draws neither. Through every other camera as before.

const AT: Vector2 = Vector2(240.0, 200.0)


func run() -> Array[String]:
	var flat: Flat3D = Flat3D.new()
	var r: Raise3D = add_node(Raise3D.new()) as Raise3D
	r.setup(Ground3D.new(), null)
	for last: bool in [true, false] as Array[bool]:
		MapCam.use(MapCam.MA)
		_check_runs(r, flat, last)
	MapCam.use(MapCam.LAND)
	var v: AltarRaise = _raise(true)
	v.advance(5)
	r.follow(v, flat)
	check(r.ring == null and r.shaft == null and v.flare.visible, "in every other look the flat game's are drawn")
	v.free()
	MapCam.use(MapCam.OLD)
	flat.free()
	return failures


func _raise(last: bool) -> AltarRaise:
	var v: AltarRaise = AltarRaise.new(AT, 192.0, last)
	v.auto_tick = false
	add_node(v)
	return v


func _check_runs(r: Raise3D, flat: Flat3D, last: bool) -> void:
	var v: AltarRaise = _raise(last)
	v.hold(10, Callable())
	r.follow(v, flat)
	check(r.ring != null and not r.ring.visible and not r.shaft.visible and not r.light.visible, "ready while it waits for the camera")
	var ring: MeshInstance3D = r.ring
	var far: float = 0.0
	var bright: float = 0.0
	v.advance(10)
	for age: int in Config.ALTAR_RAISE_RING_TICKS:
		r.follow(v, flat)
		var reach: float = r._ring_look.get_shader_parameter(&"reach")
		check_eq(reach, v.reach(age), "the line is where the rules have it")
		far = maxf(far, reach)
		bright = maxf(bright, r.light.light_energy)
		if not r.ring.visible or not r.shaft.visible or last and v.flare.visible:
			fail("tick %d: both run, and not the flat game's" % age)
			break
		v.advance(1)
	check(r.ring == ring and far > 190.0 and far <= 192.0, "one ring, out to the new light's edge (%.1f)" % far)
	check(is_equal_approx(bright, Raise3D.LIGHT * (1.0 if last else Raise3D.SLIM)), "its light is as strong as the shaft is wide (%.2f)" % bright)
	var box: AABB = r.ring.mesh.get_aabb()
	check(box.size.x * 0.5 / Ground3D.PX > 192.0, "the cloth reaches past it")
	v.advance(5)
	r.follow(v, flat)
	check(not r.ring.visible and not r.shaft.visible and not r.light.visible, "then both are over")
	v.free()
	r.follow(null, flat)
	check(r.ring == null and r.shaft == null and r.light == null, "and gone with it")
