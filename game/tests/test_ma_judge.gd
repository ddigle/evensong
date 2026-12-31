extends "res://tests/base_test.gd"
## The judgement's sword in the look "ma": the old one's hilt on a blade of flat faces (Casts3D._steel_sword).


func run() -> Array[String]:
	MapCam.use(MapCam.OLD)
	var was: ArrayMesh = Casts3D.sword_mesh()
	check_eq(was.get_surface_count(), 1, "every other look has the sword of px")
	MapCam.use(MapCam.MA)
	var m: ArrayMesh = Casts3D.sword_mesh()
	check(m != was and m == Casts3D.sword_mesh(), "this one has its own, made once")
	MapCam.use(MapCam.OLD)
	check(Casts3D.sword_mesh() == was, "and the others keep theirs")
	check_eq(m.get_surface_count(), 2, "a hilt and a blade")
	var px: float = Casts3D.PX
	var whole: AABB = m.get_aabb()
	check(absf(whole.size.y - was.get_aabb().size.y) < 0.5 * px and absf(whole.position.y) < 0.01 and absf(whole.size.x - was.get_aabb().size.x) < px, "as large as it was (%s, %s)" % [whole, was.get_aabb()])
	var a: Array = m.surface_get_arrays(1)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var faces: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var hues: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var seen: Dictionary[Color, float] = {}  # which way each hue of the front faces
	var inward: int = 0
	for i: int in range(0, at.size(), 3):
		var mid: Vector3 = (at[i] + at[i + 1] + at[i + 2]) / 3.0
		if (at[i + 1] - at[i]).cross(at[i + 2] - at[i]).length() < 1e-9:
			continue  # the point
		inward += int(faces[i].z * mid.z < 0.0)
		if mid.z > 0.0:
			check(not seen.has(hues[i]) or signf(seen[hues[i]]) == signf(mid.x) or absf(hues[i].a - Casts3D.STEEL.edge.a / 2.0) < 0.01, "one hue a side (%s)" % hues[i])
			seen[hues[i]] = mid.x
	check_eq(inward, 0, "every face looks out")
	var marks: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var ought: Array = Array(hues).map(func(c: Color) -> float: return 2.0 if absf(c.a - Casts3D.STEEL.edge.a / 2.0) < 0.01 else 1.0)
	check_eq(Array(marks).map(func(v: Vector2) -> float: return v.y), ought, "the edge's line, and that alone, goes on before the player")
	check_eq(seen.size(), 3, "a light side, a dark side and the edge (%s)" % [seen.keys()])
	var top: float = at[0].y
	var low: float = at[0].y
	var wide: float = 0.0
	for v: Vector3 in at:
		top = maxf(top, v.y)
		low = minf(low, v.y)
		wide = maxf(wide, absf(v.x))
	check(is_equal_approx(top, (Casts3D.SWORD.size() - Casts3D.HILT_ROWS) * px) and is_zero_approx(low) and wide <= 2.5 * px, "from under the guard to the point (%.3f to %.3f, %.3f wide)" % [top, low, wide])
	return failures
