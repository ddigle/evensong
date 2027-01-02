extends "res://tests/base_test.gd"
## View only: a tree that goes over (Solids3D). Where the picture is of whole dots it breaks off its stump, its leaves keep the picture they had, and no bare mass
## shows where its crown's underside was; through every other camera it goes over as it did.

const FOOT: Vector3 = Vector3(20.0, 0.5, 12.0)


func run() -> Array[String]:
	MapCam.use(MapCam.MA)
	var was: bool = Solids3D.crowned
	for crowned: bool in [false, true] as Array[bool]:
		Solids3D.crowned = false
		if crowned:
			Solids3D.crown(Village.Kind.RIVER)
			if not Solids3D.crowned:
				continue  # a build without the river village's art
		for i: int in SolidArt.TREES:
			_check_cut(StringName("tree_%d" % i))
			_check_leaves(StringName("tree_%d" % i))
		_check_fall(true)
	Solids3D.crowned = false
	_check_ahead()
	_check_wood()
	MapCam.use(MapCam.LAND)
	_check_fall(false)
	Solids3D.crowned = was
	MapCam.use(MapCam.OLD)
	return failures


## They are made as a map is opened: reading a model back makes the picture wait.
func _check_ahead() -> void:
	Felled._made.clear()
	var s: Solids3D = Solids3D.new()
	add_node(s)
	s.setup(SolidStage.new(), Ground3D.new())
	for i: int in SolidArt.TREES:
		check(Felled._made.has(Solids3D.mesh(StringName("tree_%d" % i))), "tree %d is ready to go over" % i)


## The bark of stems and roots and the rings where one was cut are told by where a point is in the model (bark.gdshaderinc).
func _check_wood() -> void:
	var bark: String = FileAccess.get_file_as_string("res://view3d/bark.gdshaderinc")
	var solid: String = FileAccess.get_file_as_string("res://view3d/solid.gdshaderinc")
	check(bark.contains("STEM = vec2(0.0, %.1f);" % Felled.STEM), "round where the stem stands")
	var high: RegExMatch = RegEx.create_from_string("STEM_HIGH = ([0-9.]+);").search(bark)
	check(high != null and solid.contains("const vec4 TRUNK = vec4(-0.5, 0.5, 1.7, %s);" % high.get_string(1)), "as high as the stem is for the window in it")
	var cut: RegExMatch = RegEx.create_from_string("at\\.y > ([0-9.]+) && at\\.y < ([0-9.]+) \\? sawn").search(bark)
	check(cut != null, "where it may be cut")
	if cut != null:
		var top: float = Solids3D.mesh(&"stump").get_aabb().end.y
		check(top > cut.get_string(1).to_float() and top < cut.get_string(2).to_float(), "a stump's top (%.2f) is" % top)
	for file: String in ["solid.gdshader", "burning.gdshader"] as Array[String]:
		var code: String = FileAccess.get_file_as_string("res://view3d/" + file)
		var gate: int = code.find("if (look_dots > 1.5%s && UV2.y <= 0.0) {" % (" && tree_tall != 0.0" if file == "solid.gdshader" else ""))  # no wall, no altar, no leaf
		check(gate > 0 and code.find("wood_of(", gate) > gate and code.count("wood_of(") == 1, "%s: in whole dots and in no other look, on trees alone and not on their leaves" % file)


func _felled(key: StringName) -> Felled:
	return Felled.of(Solids3D.mesh(key), Solids3D.mesh(&"stump"))


## Nothing of it is lower than where its stump ends, and it is not hollow there.
func _check_cut(key: StringName) -> void:
	var f: Felled = _felled(key)
	var stump: float = Solids3D.mesh(&"stump").get_aabb().end.y
	var low: float = INF
	var a: Array = f.mesh.surface_get_arrays(0)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var of: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i: int in of:
		low = minf(low, at[i].y)
	check_between(low, stump - 0.05, stump, "%s is cut at its stump's top" % key)
	check_between(f.half, 0.15, 0.45, "%s: and is as thick there as a trunk" % key)
	var end: Array = f.mesh.surface_get_arrays(1)
	var round_: PackedVector3Array = end[Mesh.ARRAY_VERTEX]
	var down: PackedVector3Array = end[Mesh.ARRAY_NORMAL]
	var wide: float = 0.0
	var wrong: int = 0
	of = end[Mesh.ARRAY_INDEX]
	for i: int in of:
		wide = maxf(wide, Vector2(round_[i].x, round_[i].z + 0.5).length())
		wrong += int(absf(round_[i].y - low) > 0.01 or down[i].y > -0.9)
	check(wrong == 0 and absf(wide - f.half) < 0.02, "%s: its end is closed, as wide as it is (%.2f, %.2f), %d off" % [key, wide, f.half, wrong])


## As it begins to lean each clump is where it was, as it was; and more come on the sides that were hidden.
func _check_leaves(key: StringName) -> void:
	var was: PackedVector3Array = Solids3D.mesh(key).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var a: Array = _felled(key).mesh.surface_get_arrays(0)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var told: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var back: Vector3 = MapCam.now.back()
	var right: Vector3 = Vector3.UP.cross(back).normalized()
	var up: Vector3 = back.cross(right)
	var clumps: int = 0
	var off: int = 0
	var more: int = 0
	var bare: int = 0
	var marks: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var unmarked: int = 0
	for i: int in at.size():
		var kind: float = told[i * 4 + 3]
		unmarked += int(Solids3D.crowned and kind > 0.0 and marks[i].y <= 0.0)
		var seen: Vector3 = at[i] + right * told[i * 4] + up * told[i * 4 + 1] + back * told[i * 4 + 2]
		clumps += int(kind == 1.0)
		more += int(kind == 2.0)
		if i < was.size():
			off += int(seen.distance_to(was[i]) > 0.002)
		elif kind == 2.0:
			bare += int(at[i].y < Felled.LEAVES_FROM - 0.2)
	check_eq(unmarked, 0, "%s: a crown's leaves are marked, or bark comes on them (solid.gdshader)" % key)
	check(clumps >= 4 * 60 and off == 0, "%s: %d clumps, %d corners not where they were" % [key, clumps / 4, off])
	check(more >= 4 * 20 and bare == 0, "%s: %d more where none were, %d of them by the trunk" % [key, more / 4, bare])


## It turns about the rim of its stump (`dotted`; else about its foot), comes to lie, and is gone.
func _check_fall(dotted: bool) -> void:
	var s: Solids3D = Solids3D.new()
	add_node(s)
	var m: MeshInstance3D = MeshInstance3D.new()
	var tree: Mesh = Solids3D.mesh(&"tree_0")
	m.mesh = tree
	m.position = FOOT
	s.add_child(m)
	s._fell(m, Ground3D.px_of(FOOT), Color.WHITE)
	if not check(s.falling.size() == 1, "it goes over"):
		return
	var f: Solids3D.Falling = s.falling[0]
	check_eq(m.mesh == tree, not dotted, "dotted %s: as the model that stands" % dotted)
	var pin: Vector3 = f.hinge
	check_between(pin.y, 0.5 if dotted else 0.0, 0.65 if dotted else 0.0, "dotted %s: what it goes over on" % dotted)
	var wander: float = 0.0
	for i: int in 30:
		s._fall(Solids3D.FALL_TIME / 30.0)
		wander = maxf(wander, (m.transform * pin).distance_to(FOOT + pin))
	check(wander < 0.001, "dotted %s: that stays where it is (%.4f)" % [dotted, wander])
	var leans: float = rad_to_deg(m.basis.y.normalized().angle_to(Vector3.UP))
	check_between(leans, 50.0, 85.0, "dotted %s: how far it has gone over" % dotted)
	s._fall(Solids3D.LIE_TIME + Solids3D.GONE_TIME * 0.9)
	if dotted:
		check((m.transform * m.get_aabb()).end.y < FOOT.y + 0.6, "then it is all but under the ground (%.2f)" % (m.transform * m.get_aabb()).end.y)
	else:
		check(m.position.is_equal_approx(FOOT), "its foot stays (%s)" % m.position)
	s._fall(Solids3D.GONE_TIME * 0.2)
	check(s.falling.is_empty(), "dotted %s: and is gone" % dotted)
