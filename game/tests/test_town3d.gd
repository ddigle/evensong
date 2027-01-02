extends "res://tests/base_test.gd"
## The river village's picture (Town3D, R112): that its shaders' numbers are the camera's and the layout's, the scene made of nothing but its own
## files, what shows at which tier and hour, the water and the planks under the feet, and the way down and up again with it kept. A build without
## the art draws the village plain (test_river_village.gd). Headless draws nothing: how it looks is for a window.

const KIND: int = Village.Kind.RIVER
const SHADERS: String = "res://view3d/town/"
const NEAR: float = 0.002
## The bell tower's plot in the village: its north-west tile of 3 x 2 (docs/design/life-days.md).
const TOWER: Vector2 = Vector2(26, 8)


func run() -> Array[String]:
	_check_only_here()
	_check_tower()
	_check_feet()
	_check_ring()
	_check_north()
	_check_told()
	_check_spare()
	_check_beds()
	_check_air()
	_check_veil()
	await _check_let_go()
	if not Town3D.is_drawn(KIND):
		check(true, "no art here: nothing of it is asked")
		return failures
	_check_camera()
	_check_files()
	_check_mixed()
	await _check_shown()
	return failures


## What the start menu had read goes when the world picked has another village: at once if it is there, else as soon as it is. A bare scene stands in for
## the village's, which a build may lack and whose textures are not to be read on another thread here (TallSheet.ask).
func _check_let_go() -> void:
	var file: String = "user://test_let_go_%d.tscn" % OS.get_process_id()
	var bare: PackedScene = PackedScene.new()
	var node: Node3D = Node3D.new()
	bare.pack(node)
	node.free()
	check_eq(ResourceSaver.save(bare, file), OK, "the bare scene is written")
	Town3D.let_go()
	check(Town3D._asked.is_empty(), "nothing was asked for: nothing to let go")
	if ResourceLoader.load_threaded_request(file) != OK:
		fail("%s is not read on another thread" % file)
		return
	Town3D._asked = file
	Town3D.let_go()
	for i: int in 600:
		if Town3D._asked.is_empty():
			break
		await tree.process_frame
	check(Town3D._asked.is_empty(), "what was asked for goes")
	check_eq(ResourceLoader.load_threaded_get_status(file), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "and nobody waits for it any more")
	DirAccess.remove_absolute(file)


## `const <type> <name> = <type>(a, b, ...)` or `= a` in a shader's file.
func _numbers(file: String, what: String) -> PackedFloat64Array:
	var re: RegEx = RegEx.create_from_string("const \\w+ %s(?:\\[\\d+\\])? = ([^;]+);" % what)
	var m: RegExMatch = re.search(FileAccess.get_file_as_string(SHADERS + file))
	var out: PackedFloat64Array = []
	if m == null:
		fail("%s: no %s" % [file, what])
		return out
	var told: String = m.get_string(1)
	for part: String in told.substr(told.rfind("(") + 1).trim_suffix(")").split(","):
		out.append(part.to_float())
	return out


func _near(got: PackedFloat64Array, want: PackedFloat64Array, what: String) -> void:
	var ok: bool = got.size() == want.size()
	for i: int in got.size():
		ok = ok and absf(got[i] - want[i]) <= NEAR * maxf(absf(want[i]), 1.0)
	check(ok, "%s: %s, by the game %s" % [what, got, want])


func _check_camera() -> void:
	var cam: MapCam = MapCam.LAND
	var from: Vector3 = cam.back()
	_near([from.x, from.y, from.z], [0.0, 0.46330, 0.88620], "the way to the camera, as the art was made with")
	var play: Vector4 = cam.play()
	_near([play.x, play.y, play.z, play.w], [25.749, 1.12924, 1.18560, 1.0], "how deep the player stands, how deep and how far hidden what lies behind him, a blur")
	_near([cam.edge().x, cam.edge().y], [6.943, 1.126], "the picture's lower edge")
	check_eq(MapCam.MA.play().w, 0.0, "the turned look has no blur")
	var l: Village.Layout = Village.layout(KIND)
	var at: Vector2 = -l.land.middle - Vector2(0.5, 0.5)
	_near(_numbers("cam.gdshaderinc", "LAND"), [at.x, at.y, at.x + l.size.x, at.y + l.size.y], "the village's land")


## The houses' places in the window's shader are the layout's: each foot blocks.
func _check_veil() -> void:
	var l: Village.Layout = Village.layout(KIND)
	var x: PackedFloat64Array = _numbers("veil.gdshaderinc", "WX")
	var z: PackedFloat64Array = _numbers("veil.gdshaderinc", "WZ")
	for row: String in ["WX", "WZ", "WW", "WD", "WG", "WT"]:
		if not check(_numbers("veil.gdshaderinc", row).size() == 10, "%s: nine houses and the bell tower" % row):
			return
	var code: String = FileAccess.get_file_as_string(SHADERS + "veil.gdshaderinc")
	check(code.count("i < 10") == 2 and not code.contains("i < 9"), "and all of them are gone through")
	for f: String in ["house", "shed", "chapel", "chapel_stand"]:
		var at: String = FileAccess.get_file_as_string(SHADERS + f + ".gdshader")
		check(at.contains("float sawn = house_left(VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy);") and at.contains("if (sawn == 0.0) { discard; }") and at.count("*= sawn") == 2 and not at.contains("house_near("), "%s: cut by house_left, darker where it is cut" % f)
	var low: PackedFloat64Array = _numbers("veil.gdshaderinc", "WG")
	var top: PackedFloat64Array = _numbers("veil.gdshaderinc", "WT")
	for i: int in 10:
		check(top[i] > low[i] + 1.0, "house %d goes from its ridge down to its floor" % i)
	# the number of its building is laid over how far its window is open, 4 for each, and everybody takes it off again; a shadow's own look is never cut
	check(code.contains("own_ + 4.0 * which_") and code.contains("open_ = mod(open_, 4.0);") and code.contains("mod(veil_b, 4.0) < 0.02") and code.contains("int(veil_b / 4.0) - 1"), "the building's number")
	check(code.contains("|| dot(inv[2].xyz, LOOK_FROM) < 0.995) return 1.0;"), "a shadow stays whole")
	var goes: PackedFloat64Array = _numbers("veil.gdshaderinc", "GOES")
	check(goes.size() == 2 and goes[0] < 0.5 and goes[1] > 0.5, "what goes at once goes while the house does")
	_near([x[9], z[9]], [TOWER.x + 1.5 - l.land.middle.x - 0.5, TOWER.y + 1.0 - l.land.middle.y - 0.5], "the bell tower's place")
	var half: PackedFloat64Array = _numbers("veil.gdshaderinc", "WW")
	var deep: PackedFloat64Array = _numbers("veil.gdshaderinc", "WD")
	# where the picture is of whole dots no window is opened: who is behind a roof shows through it, by the same table (Roofs)
	check(code.contains("if (look_dots > 1.5 || open_ < 0.02"), "no window in the picture of dots")
	check_eq([Roofs.AT.size(), Roofs.HALF.size(), Roofs.HIGH.size(), Roofs.TOWER], [10, 10, 10, 9], "the same ten, the tower the last")
	for i: int in 10:
		_near([x[i], z[i], half[i], deep[i], low[i], top[i]], [Roofs.AT[i].x, Roofs.AT[i].y, Roofs.HALF[i].x, Roofs.HALF[i].y, Roofs.HIGH[i].x, Roofs.HIGH[i].y], "house %d" % i)
	_near(goes, [Roofs.GOES.x, Roofs.GOES.y], "and when one is gone")
	# and of those on a plot none before the plot is up: the chapel and the farm stand from the beginning
	var d: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, KIND)
	d.progress = WorldProgress.new()
	check_eq(Roofs.standing(d), 0b11, "a new world has two of them")
	d.progress.altar_tier = 2
	for e: EditLog.WorldEdit in Village.raise_edits(d, 2, [] as Array[Vector2], WorldItems.reserved_feet(d)):
		EditLog.apply_to_data(d, e)
	check_eq(Roofs.standing(d), Roofs.ALL & ~(1 << Roofs.TOWER), "in the end all but the tower, of which Tower3D tells")
	for i: int in 9:
		var c: Vector2i = Vector2i((Vector2(x[i], z[i]) + l.land.middle + Vector2(0.5, 0.5)).floor())
		check(l.solid.has(c) or l.plot_at.has(c), "house %d stands on blocked ground (%s)" % [i, c])


## All that the scene needs is in its folder or the shaders'.
func _check_files() -> void:
	for path: String in ResourceLoader.get_dependencies(Town3D.SCENE):
		var at: String = path.get_slice("::", path.get_slice_count("::") - 1)
		check(at.begins_with(Town3D.FOLDER) or at.begins_with(SHADERS), "the scene needs %s" % at)
	for f: String in TownTones3D.LOOKS:
		var img: Image = load(Town3D.FOLDER + "lut_%s.webp" % f) as Image
		check(img != null and img.get_size() == Vector2i(TownTones3D.N, TownTones3D.N * TownTones3D.N), "the colours of the %s" % f)


## The bell tower in pictures of its own goes by the plain solids in its place: which stage shows, where, how far up it has come, how its bell leans. It is made here of
## plain boxes: the true one is no part of the repository.
func _check_tower() -> void:
	var root: Node3D = Node3D.new()
	for i: int in 6:
		var g: MeshInstance3D = MeshInstance3D.new()
		g.name = Tower3D.BELL if i == 5 else StringName("part_%d" % i)
		g.set_meta(&"state", mini(i, 4))
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load(SHADERS + "chapel.gdshader") as Shader
		if i == 4:
			m.set_meta(&"hours", {"glow": [0.0, 0.5, 1.0]})
		g.material_override = m
		root.add_child(g)
		g.owner = root
	var scene: PackedScene = PackedScene.new()
	scene.pack(root)
	root.free()
	var town: Node3D = Node3D.new()
	town.position = Vector3(40.0, 0.0, 30.0)
	add_node(town)
	var tower: Tower3D = Tower3D.new()
	tower.setup(scene)
	town.add_child(tower)
	var plants: ShaderMaterial = ShaderMaterial.new()
	plants.shader = load(SHADERS + "plants.gdshader") as Shader
	tower.plants.append(plants)
	check_eq(tower.by_hour().size(), 1, "what changes with the hour is the village's to change")
	var stage: SolidStage = SolidStage.new()
	var solids: Solids3D = Solids3D.new()
	add_node(solids)
	solids.setup(stage, Ground3D.new())
	solids.aside = Tower3D.holds
	tower.follow(solids)
	check(tower.at == -1 and _shown_of(tower).is_empty(), "nothing there: nothing shows")
	var foot: Vector2 = Vector2(320.0, 160.0)
	var seen: SolidStage.Seen = null
	for i: int in Solids3D.TOWERS.size():
		if seen != null:
			stage.drop(seen)
			seen.sprite.free()
		seen = stage.make(Solids3D.TOWERS[i], foot)
		add_node(seen.sprite)
		solids.follow(0.0)
		tower.follow(solids)
		check(tower.at == i and _shown_of(tower).size() == (2 if i == 4 else 1), "stage %d: its own things (%s)" % [i, _shown_of(tower)])
		check(not solids.shown[seen].visible, "and not the plain solid")
		check(tower.global_position.is_equal_approx(solids.shown[seen].global_position), "in its place")
		var bare: Vector4 = plants.get_shader_parameter(&"bare")
		check(bare == (Vector4.ZERO if i < Tower3D.CLEARED else Vector4(tower.position.x, tower.position.z, Tower3D.PLOT.x, Tower3D.PLOT.y)), "stage %d: what grows there (%s)" % [i, bare])
	var bell: SolidStage.Seen = stage.make(Solids3D.BELL, foot)
	seen.hang(bell.sprite, Solids3D.BELL_AT)
	add_node(bell.sprite)
	stage.strike(bell)
	for i: int in 12:
		solids.follow(1.0 / 60.0)
	tower.follow(solids)
	var lean: float = tower._bell.get_shader_parameter(&"rest")
	check(absf(lean) > 0.1 and lean == solids.lean(bell), "its bell leans as that one's does (%.2f)" % lean)
	seen.sprite.self_modulate.a = 0.4
	solids.follow(0.0)
	solids.follow(0.0)
	tower.follow(solids)
	check(tower.position.y < -0.5 and tower.at == 4, "it comes up out of the ground with it (%.2f)" % tower.position.y)
	seen.sprite.visible = false
	solids.follow(0.0)
	tower.follow(solids)
	check(tower.at == -1 and _shown_of(tower).is_empty(), "hidden with it")
	for n: Node in [seen.sprite, bell.sprite, solids, town] as Array[Node]:
		n.queue_free()


func _shown_of(tower: Tower3D) -> Array[StringName]:
	var out: Array[StringName] = []
	for n: Node3D in tower._parts:
		if n.visible:
			out.append(n.name)
	return out


func _check_mixed() -> void:
	var by: Dictionary = {"rim": [Vector3.ONE, Vector3.ONE, Vector3.ONE], "late": [0.0, 0.4, 0.9]}
	Town3D._moonlit(by)
	check(by == {"rim": [Vector3.ONE, Vector3.ONE, Town3D.MOON["rim"]], "late": [0.0, 0.4, 0.9]}, "the moon lights the edges of leaves, and only at night")
	var t: Town3D = Town3D.new()
	t.from = 0
	t.to = 1
	t.share = 0.25
	check_eq(t.mixed([0.0, 4.0, 8.0]), 1.0, "a quarter of the way to the dusk")
	check_eq(t.mixed([true, false, true]), true, "a yes or no changes half way")
	t.share = 0.5
	check_eq(t.mixed([true, false, true]), false, "then")
	for at: Vector3 in [Vector3(0, 0.0, Town3D.DAY_LIFT), Vector3(0, 1.0, 1.0), Vector3(1, 0.5, 1.0), Vector3(1, 1.0, 1.0)] as Array[Vector3]:
		t.from = int(at.x)
		t.to = t.from + 1
		t.share = at.y
		check(absf(t.lift() - at.z) < 0.001, "people take more of the light by day alone (%d, %.1f)" % [t.from, t.share])
	t.free()


## The feet are on the planks and at the water's rim, never on its bed; elsewhere on the ground.
func _check_feet() -> void:
	var l: Village.Layout = Village.layout(KIND)
	var land: VillageLand = l.land
	for i: int in land.decks.size():
		var px: Vector2 = (land.decks[i].get_center() + land.middle + Vector2(0.5, 0.5)) * Config.TILE
		check(is_equal_approx(land.feet_at(px), land.deck_tops[i].x), "planks %d carry" % i)
		check(land.is_wet(px), "over water")
	for c: Vector2i in l.water:
		var px: Vector2 = (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE
		if land.is_wet(px):
			check(land.feet_at(px) >= minf(land.water.x, land.water.y), "%s: over the water" % c)
	var dry: Vector2 = (Vector2(l.altar) + Vector2(1.5, 4.5)) * Config.TILE
	check(not land.is_wet(dry) and land.feet_at(dry) == land.height_at(dry), "on the ground elsewhere")


## The darker corners' band covers all that corners.gdshader darkens: a place left out is one where it does nothing.
func _check_ring() -> void:
	for foot: float in [0.0, 0.2]:
		var from: float = 0.6
		var band: PackedVector2Array = Town3D.ring(from, foot)
		var hole: PackedVector2Array = []
		var edge: PackedVector2Array = []
		for i: int in range(0, band.size() - 2, 2):
			edge.append(band[i])
			hole.append(band[i + 1])
		for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE] as Array[Vector2]:
			check(Array(edge).any(func(p: Vector2) -> bool: return p.distance_to(corner) < 0.0001), "it reaches the corner %s" % corner)
		var wrong: int = 0
		for y: int in 41:
			for x: int in 41:
				var at: Vector2 = Vector2(x, y) / 40.0
				if Geometry2D.is_point_in_polygon(at, hole):
					wrong += int(((at - Vector2(0.5, 0.5)) * 2.0).length() / sqrt(2.0) > from + 0.0001 or foot > 0.0 and at.y > 0.8801)
		check_eq(wrong, 0, "nothing in its hole is darkened (foot %.1f)" % foot)
		check(Geometry2D.is_point_in_polygon(Vector2(0.5, 0.5), hole) and Geometry2D.is_point_in_polygon(Vector2(0.5, 0.15), hole), "and the middle is left alone")


## In the turned look the soft light about a lamp stands round that lamp and faces the camera; one that belongs to none stays, the chapel door's goes there, and
## the shafts beside them are left as they are.
func _check_air() -> void:
	var from: PackedVector3Array = [Vector3(5.0, 1.9, 3.4), Vector3(9.0, 1.0, 9.0), Town3D.AIR_OF_DOOR[0], Vector3(5.0, 1.9, 3.4)]
	var kinds: PackedFloat32Array = [1.0, 1.0, 1.0, 0.1]
	var at: PackedVector3Array = []
	var told: PackedColorArray = []
	var uv: PackedVector2Array = []
	var by: PackedInt32Array = []
	for n: int in from.size():
		for q: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)] as Array[Vector2]:
			var high: float = (q.y if q.y > 0.0 else q.y * Town3D.AIR_BELOW) + (Town3D.AIR_BELOW - 1.0) / 2.0  # as the scene's are, `from` where UV is 0
			at.append(from[n] + Vector3(q.x, high * 0.8, -high * 0.6) * 1.5)
			uv.append(q)
			told.append(Color(0.0, kinds[n], 0.6))
		for k: int in [0, 1, 2, 0, 2, 3] as Array[int]:
			by.append(n * 4 + k)
	var all: Array = []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = at
	all[Mesh.ARRAY_COLOR] = told
	all[Mesh.ARRAY_TEX_UV] = uv
	all[Mesh.ARRAY_INDEX] = by
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	var lamp: Vector3 = Vector3(5.0, 2.0, 3.0)
	var before: Vector3 = MapCam.MA.back() * Town3D.AIR_BEFORE
	var hung: Array = Town3D.air_about(mesh, [lamp, Vector3(5.0, 2.0, 1.0)], MapCam.MA).surface_get_arrays(0)
	var got: PackedVector3Array = hung[Mesh.ARRAY_VERTEX]
	var tells: PackedColorArray = hung[Mesh.ARRAY_COLOR]
	for n: int in from.size():
		for k: int in range(n * 4, n * 4 + 4):
			check(absf(tells[k].g - (Town3D.AIR_LAMP if n in [0, 2] else kinds[n])) < 0.01, "only a lamp's light is told to leave its lamp out (%d: %f)" % [n, tells[k].g])
	var homes: Dictionary[int, Vector3] = {0: lamp + before, 2: Town3D.AIR_OF_DOOR[1] + before}
	for n: int in homes:
		var top: Vector3 = (got[n * 4] + got[n * 4 + 1]) / 2.0
		var low: Vector3 = (got[n * 4 + 2] + got[n * 4 + 3]) / 2.0
		check(top.lerp(low, 1.0 / (1.0 + Town3D.AIR_BELOW)).distance_to(homes[n]) < 0.01, "the light %d is round %s, not %s" % [n, homes[n], top.lerp(low, 1.0 / (1.0 + Town3D.AIR_BELOW))])
		check(absf((got[n * 4 + 1] - got[n * 4]).dot(MapCam.MA.back())) < 0.01 and absf((top - low).dot(MapCam.MA.back())) < 0.01, "and faces the camera")
		check((got[n * 4 + 1] - got[n * 4]).distance_to(MapCam.MA.turned(Vector3.RIGHT) * 3.0) < 0.01, "as wide as it was, its right to the right")
		check(top.y > low.y and absf(top.distance_to(low) - 1.5 * (1.0 + Town3D.AIR_BELOW)) < 0.01, "as high as it was, its top above")
	for n: int in [1, 3] as Array[int]:
		for k: int in range(n * 4, n * 4 + 4):
			check(got[k].distance_to(at[k]) < 0.001, "the light of no lamp and a shaft stay where they are (%d)" % n)


## Past the village's north edge the wood along it goes within Town3D.NORTH_SEC, stays gone a step back in, and is back in the village. The wood lies on
## the village's own land, north of the altar.
func _check_north() -> void:
	var grove: float = _numbers("far.gdshaderinc", "GROVE")[0]
	check(grove > _numbers("cam.gdshaderinc", "LAND")[1] and grove < -4.0, "the wood ends on the village's land, before the altar")
	var data: WorldData = SurfaceGen.generate(1, Config.MAP_SIZE, KIND)
	var edge: float = Village.rect(data).position.y / Ground3D.A
	var t: Town3D = Town3D.new()
	t._data = data
	var m: ShaderMaterial = ShaderMaterial.new()
	t._far_mats.append(m)
	var x: float = Village.rect(data).get_center().x
	t.seen_from(Vector3(x, 0, edge + 0.5), 0.1)
	check_eq(m.get_shader_parameter(&"north"), 0.0, "it stands for who is inside, at the first look")
	t.seen_from(Vector3(x, 0, edge - 0.1), Town3D.NORTH_SEC / 2.0)
	var half: float = m.get_shader_parameter(&"north")
	check(is_equal_approx(half, 0.5), "half gone half way")
	t.seen_from(Vector3(x, 0, edge - 0.1), Town3D.NORTH_SEC)
	check_eq(m.get_shader_parameter(&"north"), 1.0, "gone past the edge")
	t.seen_from(Vector3(x, 0, edge + Town3D.NORTH_BACK / 2.0), 1.0)
	check_eq(m.get_shader_parameter(&"north"), 1.0, "and still a step back in")
	t.seen_from(Vector3(x, 0, edge + Town3D.NORTH_BACK + 0.1), 1.0)
	check_eq(m.get_shader_parameter(&"north"), 0.0, "back inside")
	# The wood behind the village: the same, by its own lines, and it never stays half gone.
	var home: Vector3 = Town3D.middle_of(data)
	t.position = home
	t._away = -1.0
	var side: float = Village.rect(data).end.x
	for past: PackedVector3Array in [
			PackedVector3Array([home + Vector3(0, 0, Town3D.AWAY - 0.1), home + Vector3(0, 0, Town3D.AWAY + 0.1), home + Vector3(0, 0, Town3D.AWAY + Town3D.AWAY_BACK + 0.1)]),
			PackedVector3Array([Vector3(side + 0.1, 0, home.z), Vector3(side - 0.1, 0, home.z), Vector3(side - Town3D.AWAY_BACK - 0.1, 0, home.z)])] as Array[PackedVector3Array]:
		t.seen_from(past[2], 0.1)
		check_eq(m.get_shader_parameter(&"away"), 0.0, "it stands behind the village")
		t.seen_from(past[0], Town3D.AWAY_SEC / 2.0)
		var some: float = m.get_shader_parameter(&"away")
		check(is_equal_approx(some, 0.5), "past the line it goes")
		t.seen_from(past[0], Town3D.AWAY_SEC)
		check_eq(m.get_shader_parameter(&"away"), 1.0, "all of it, though he stands still")
		t.seen_from(past[1], 1.0)
		check_eq(m.get_shader_parameter(&"away"), 1.0, "a step over the line it is still gone")
		t.seen_from(past[2], 1.0)
		check_eq(m.get_shader_parameter(&"away"), 0.0, "and back farther in")
	t.free()


## A warning on the ground is covered by no plant and darkened by no tree: all that Town3D.TOLD names asks for it.
func _check_told() -> void:
	for file: String in Town3D.TOLD:
		var code: String = FileAccess.get_file_as_string(SHADERS + file)
		check("told.gdshaderinc" in code and ("before_warning(" in code or "warning_at(" in code), "%s asks for the warnings" % file)
	var field: String = FileAccess.get_file_as_string("res://view3d/card.gdshader")
	check(FileAccess.get_file_as_string("res://view3d/town/told.gdshaderinc").count("if (!signs_any)") == 2, "and none asks while there is none")
	check("warned.gdshaderinc" in field and "warned(ground_behind(spot, " in field, "and the field's grass, where it is after it is turned")


## The trees' shade lies over the whole picture: laid once more where the folk's mark is, it gives them back their part of it, and goes with the hours as the first.
func _check_spare() -> void:
	var t: Town3D = Town3D.new()
	var pools: ShaderMaterial = ShaderMaterial.new()
	pools.shader = load("res://view3d/town/pools.gdshader") as Shader
	pools.set_shader_parameter(&"crown", 0.5)
	pools.set_meta(&"hours", {"crown": [0.5, 0.2, 0.0]})
	t._mats.append(pools)
	t.told.append(pools)
	t._spare_folk(pools)
	var on: ShaderMaterial = pools.next_pass as ShaderMaterial
	check("stencil_mode read, compare_equal, 2;\n#define ON_FOLK" in on.shader.code and not "#include \"cam" in on.shader.code, "it is laid on the folk alone")
	check_eq(on.get_shader_parameter(&"crown"), 0.5, "as deep as the first")
	check_eq(on.get_meta(&"hours"), pools.get_meta(&"hours"), "and by the same hours")
	check(t._mats.has(on) and t.told.has(on) and not t._far_mats.has(on), "whoever tells the first tells it too")
	check(not "stencil_mode" in pools.shader.code, "and the first is as it was: it asks for nobody")
	t.free()


## The village's beds give way to who walks there as the field's grass does, told by the same feet; only where the picture is drawn in dots.
func _check_beds() -> void:
	var was: MapCam = MapCam.now
	var code: String = FileAccess.get_file_as_string(SHADERS + Town3D.BEDS)
	var most: String = "trod_by[%d]" % Decor3D.FEET
	check("stands_at(" in code and most in FileAccess.get_file_as_string(SHADERS + "trod.gdshaderinc"), "the beds ask who is there, as many as the grass knows of")
	var t: Town3D = Town3D.new()
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(SHADERS + Town3D.BEDS) as Shader
	t.beds.append(m)
	var feet: PackedVector4Array = [Vector4(3.0, 4.0, 2.0, 4.0)]
	feet.resize(Decor3D.FEET)
	MapCam.now = MapCam.MA
	t.tread(feet, 1)
	check_eq(m.get_shader_parameter(&"trod_n"), 1, "one is there")
	check_eq(m.get_shader_parameter(&"trod_by"), feet, "and where")
	for cam: MapCam in [MapCam.OLD, MapCam.LAND, MapCam.CAVE] as Array[MapCam]:
		MapCam.now = cam
		t.tread(feet, 1)
		check_eq(m.get_shader_parameter(&"trod_n"), 0, "every other look stays as it was")
	MapCam.now = was
	t.free()


func _check_only_here() -> void:
	check(not Town3D.is_drawn(Village.Kind.OAK) and not Town3D.is_drawn(Village.Kind.NONE), "no other village has it")


func _check_shown() -> void:
	Village.new_kind = KIND
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--look=old"]))  # the one with a blur to put back
	add_node(main)
	await await_frames(2)
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(3)
	var town: Town3D = view.town
	if town == null:
		fail("it is not drawn")
		return
	check(view.position == -Town3D.middle_of(main.world.data) and town.global_position.is_zero_approx(), "the altar lies in the middle of the 3D world")
	var here: Vector2 = main.player.position
	check(view.ground_under(view.on_screen(here)).distance_to(here) < 2.0 * Config.TILE, "the mouse finds the ground for all that")
	check(town.altar_here, "the altar in its place is the scene's")
	var ends: ShaderMaterial = town.laid.next_pass as ShaderMaterial  # where the safe zone ends: the land's own light, and what lies on it after
	check(ends != null and ends.shader.resource_path.get_file() == "zone_rim.gdshader" and ends.render_priority < town.laid.render_priority, "the zone's end lights the land before the rest is laid")
	check_eq(ends.get_shader_parameter(&"rim_lies"), town.laid.get_shader_parameter(&"rim_lies"), "and neither lights the waves")
	check_eq(RenderingServer.shader_get_parameter_default(ends.shader.get_rid(), &"nearer"), RenderingServer.shader_get_parameter_default(town.laid.shader.get_rid(), &"nearer"),
		"as near as that: on every stone of the paving")
	for file: String in Town3D.TOLD:
		var some: Array[ShaderMaterial] = town.told.filter(func(m: ShaderMaterial) -> bool: return m.shader.resource_path.get_file() == file)
		check(not some.is_empty() and some.all(func(m: ShaderMaterial) -> bool: return m.get_shader_parameter(&"told_land") is Texture2D and m.get_shader_parameter(&"told_box") is Vector4), "%s gives way to a warning, however high the land" % file)
	check(not town.beds.is_empty() and town.beds.all(func(m: ShaderMaterial) -> bool: return m in town.told), "its beds are known (%d)" % town.beds.size())
	for m: ShaderMaterial in town.told + view.decor.told():
		var signs: Texture2D = m.get_shader_parameter(&"signs")
		var at: Vector2 = m.get_shader_parameter(&"flat_at")
		check(signs == view.flat.signs.get_texture() and at == view.flat.corner, "%s knows where they lie" % m.shader.resource_path.get_file())
	check(not view.solids.shown[main.world.altar.seen].visible, "not the game's own model")
	var plots: Array[StringName] = []
	# Whatever tree one sees on the village's own land keeps its shadow: none is cast past STANDS, where trees once were that were left out.
	var stands: PackedFloat64Array = _numbers("far.gdshaderinc", "STANDS")
	var land: PackedFloat64Array = _numbers("cam.gdshaderinc", "LAND")
	var trees: int = 0
	for p: Town3D.Piece in town.pieces:
		var wood: MeshInstance3D = p.node as MeshInstance3D
		var bark: ShaderMaterial = wood.material_override as ShaderMaterial if wood != null else null
		if bark == null or bark.shader.resource_path.get_file() != "wood.gdshader" or wood.has_meta(&"far"):
			continue
		var on: AABB = wood.transform * wood.get_aabb()
		trees += 1
		check(on.position.x > stands[0] and on.end.x < stands[2] and on.end.z < stands[3] and on.end.z > land[1], "the trees of %s cast their shadow: %s" % [wood.name, on])
	check(trees > 5, "there are trees: %d" % trees)
	for p: Town3D.Piece in town.pieces:
		if not p.plot.is_empty() and not plots.has(p.plot):
			plots.append(p.plot)
	plots.sort()
	check(plots.has(&"inn") and plots.has(&"smithy") and plots.has(&"mill") and plots.has(&"house_w") and plots.has(&"house_e"), "the houses go by their plots (%s)" % [plots])
	_check_floor_cut(main.world)
	_check_parts(view)
	var crowns: bool = ResourceLoader.exists(Solids3D.CROWNS + ".json")
	if crowns:
		await _check_crowns(view, main.world)
		Solids3D.crowned = false  # as another world would have left it
	_check_standing(town, main.world.data, "at the start")
	main.world_progress().altar_tier = 2
	main.world.altar_tier_changed()
	main.raise_village()
	town.look(true)
	_check_standing(town, main.world.data, "at the last tier")
	for v: float in [0.0, 0.3, 0.5, 0.75, 1.0]:
		view._set_hour(v)
		check_eq(view.lift, town.lift(), "the light people take at hour %.2f" % v)
		check(town.share >= 0.0 and town.share <= 1.0 and town.to == town.from + 1, "hour %.2f lies between two looks" % v)
	var home: Rect2i = main.world.data.altar_rect
	for e: EditLog.WorldEdit in AltarMove.pickup_edits(main.world.data):
		main.world.apply_edit(e)
	await await_frames(2)
	check(not town.altar_here, "the altar carried off: the scene's is gone")
	for e: EditLog.WorldEdit in AltarMove.place_edits(home):
		main.world.apply_edit(e)
	await await_frames(2)
	check(town.altar_here, "put back: there again")
	view._set_hour(0.0)
	check_eq(view.lift, Town3D.DAY_LIFT, "lifted by day")
	main.travel(Config.MAP_DUNGEON)
	await await_frames(3)
	check(view.town == null and view.position == Vector3.ZERO, "below there is none")
	check_eq(Solids3D.crowned, crowns, "a tree called up down there is one of the land above")
	check_eq(view.lift, 1.0, "and the light is not lifted")
	main.travel(Config.MAP_SURFACE)
	await await_frames(3)
	check(view.town == town and town.is_inside_tree(), "up again: the same one, not built twice")
	_check_standing(town, main.world.data, "up again")
	_check_glow(view)
	_check_new_data(town, main.world.data)
	main.queue_free()
	await await_frames(2)
	check(not is_instance_valid(town), "gone with the view")
	Village.new_kind = Village.Kind.NONE


## The land's trees wear the village's leaves, and one that is felled throws up its own.
func _check_crowns(view: View3D, world: GameWorld) -> void:
	var tree: SolidStage.Seen = null
	var others: int = 0
	for e: SolidStage.Seen in view.solids.shown:
		if e.spec != null and String(e.spec.what).begins_with("tree_"):
			tree = e
			others += int(view.solids.shown[e].mesh.surface_get_material(0) != Solids3D.material("crowns"))
	check(tree != null and others == 0, "every tree has its new crown (%d not)" % others)
	if tree == null:
		return
	var what: StringName = tree.spec.what
	world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(((tree.foot - Vector2(0.0, 1.0)) / Config.TILE).floor()), WorldData.PLACEABLE_STUMP))
	await await_frames(2)
	var felled: Array[Solids3D.Falling] = view.solids.falling
	check(felled.size() == 1 and felled[0].leaf == Solids3D._leaf(what) and felled[0].leaf != Solids3D.TURNED, "%s falls, its leaves its own" % what)


## The cheap picture never glows, whatever the hour says; the whole one does as the hour does, at once after going back.
func _check_glow(view: View3D) -> void:
	var was: bool = View3D.low
	for cheap: bool in [true, false, true, false]:
		View3D.low = cheap
		for v: float in [0.0, 1.0, 0.5, 0.0, 1.0]:
			view._set_hour(v)
			check(view.env.glow_enabled == (view.town.glows() and not cheap), "glow at hour %.1f, cheap %s" % [v, cheap])
		check(view.town.glows(), "the night glows")
		View3D.low = not cheap
		check(view.env.glow_enabled == cheap, "changed at night: at once (cheap %s)" % not cheap)
	View3D.low = was


## --bench-parts takes the scene apart and puts all of it back.
func _check_parts(view: View3D) -> void:
	var bench: BenchParts = BenchParts.new()
	bench.v = view
	var by: BenchTown = BenchTown.new(view, bench)
	var count: int = 0
	for kind: String in by._by:
		count += by._by[kind].size()
	check_eq(count, view.town.pieces.filter(func(p: Town3D.Piece) -> bool: return p.node is GeometryInstance3D).size(), "each thing is in one part")
	for kind: String in BenchTown.KINDS:
		check(by._by.has(kind), "the scene has %s" % kind)
	var before: Array = view.town.pieces.map(func(p: Town3D.Piece) -> bool: return p.node.visible)
	var rows: Dictionary[String, Callable] = by.rows()
	for row: String in rows:
		rows[row].call(false)
		rows[row].call(true)
	check_eq(view.town.pieces.map(func(p: Town3D.Piece) -> bool: return p.node.visible), before, "and all is as it was after the last")
	check(view.sun.shadow_enabled and view.cards.visible and view.cam.attributes != null and view.get_viewport().scaling_3d_scale == 1.0, "so are the light, the people, the blur and the size")


## A guest gets the surface as new data each time he comes back up: the village goes over to it, not built again; one that lies elsewhere does not.
func _check_new_data(town: Town3D, data: WorldData) -> void:
	var sent: WorldSnapshot.Packed = WorldSnapshot.encode(data)
	var got: WorldData = WorldSnapshot.unpack(sent.bytes, sent.raw_size)
	WorldProgress.of(got).altar_tier = 0
	check(got != data and town.take(got), "the same village as new data is taken")
	town.come()
	_check_standing(town, got, "as new data")
	check(town.take(data), "and back")
	town.come()
	town.position.x += 1.0
	check(not town.take(data), "one that lies elsewhere is not")
	town.position.x -= 1.0


## Under the village the flat picture keeps no grass and none of the garden's own soil, but soil tilled elsewhere (VillageFloor).
func _check_floor_cut(w: GameWorld) -> void:
	var l: Village.Layout = Village.layout(KIND)
	var garden: Vector2i = l.soil[0]
	check(w.village_floor._shade_of(garden).r > 0.5, "the garden's own soil is cut out")
	var tilled: Vector2i = Vector2i(l.altar.x + 1, l.altar.y + 6)
	var c: Vector2i = Village.origin_of(w.data) + tilled
	check(w.village_floor._shade_of(tilled).r > 0.5, "grass is cut out")
	var was: int = w.data.get_value(WorldData.Layer.FLOOR, c)
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c, Terrain.SOIL))
	check(w.village_floor._shade_of(tilled).r < 0.5, "soil elsewhere is kept")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c, was))


## What stands on a plot is seen when the plot has gone up, and only then.
func _check_standing(town: Town3D, data: WorldData, when: String) -> void:
	var wrong: int = 0
	for p: Town3D.Piece in town.pieces:
		if not p.plot.is_empty() and p.stands != Village.raised(data, p.plot):
			wrong += 1
	check_eq(wrong, 0, "%s every house stands as its plot does" % when)
