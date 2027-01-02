extends "res://tests/base_test.gd"
## View only: the solids' and the built walls' sheets four times as fine (hd2d-dungeon/src/finer.py) in the turned look, whose picture is of whole dots; the old ones in
## every other. The built walls, doors and floors are drawn anew there (fable-stations/src/walls_fine.py, floors_fine.py).

const TIMES: int = 4
const PAIRS: Dictionary[String, String] = {"res://art/hd2d/props.png": "res://art/hd2d/props_fine.png", "res://art/hd2d/dungeon.png": "res://art/hd2d/dungeon_fine.png"}


## The models whose stones are painted anew for that size (hd2d-props/src/rough.py).
const PAINTED: Array[StringName] = [&"entrance", &"entrance2_sealed", &"entrance2_open", &"entrance2_clean", &"ash_shrine", &"ash_shrine_cracked", &"ash_shrine_broken"]
## The models with pictures of their own in the fine sheet (hd2d-props/src/dots.py).
const DRAWN: Array[StringName] = [&"relic_bench_ma", &"magic_circle"]
## Those with a model of its own for that look (hd2d-props/src/benches.py, goldsmith.py).
const REMADE: Array[StringName] = [&"workbench", &"anvil", &"relic_bench"]


func run() -> Array[String]:
	_check_drawn()
	_check_painted()
	_check_remade()
	for was: String in PAIRS:
		_check_same(was, PAIRS[was])
	_check_walls()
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


## What a model has only in the fine sheet is not to be seen in the other, so the older look is as it was; and what shines of it is of that kind: the round of light
## by the candle, the lines of the circle.
func _check_drawn() -> void:
	var old: Image = LightGen.to_rgba8((load("res://art/hd2d/props.png") as Texture2D).get_image())
	var now: Image = LightGen.to_rgba8((load("res://art/hd2d/props_fine.png") as Texture2D).get_image())
	for id: StringName in DRAWN:
		var arr: Array = Solids3D.mesh(String(id), "props").surface_get_arrays(0)
		var shines: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
		var index: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var rects: Array[Rect2i] = _patches(id, old.get_size())
		var only: int = 0
		var lit: int = 0
		for i: int in rects.size():
			if not old.get_region(rects[i]).is_invisible():
				check_eq(shines[index[i * 3]].y, 0.0, "%s: nothing shines in the older look" % id)
			elif not now.get_region(Rect2i(rects[i].position * TIMES, rects[i].size * TIMES)).is_invisible():
				only += 1
				lit += int(shines[index[i * 3]].y > 0.0)
		check(only > 0 and lit > 0, "%s: %d pieces of its own, %d of them shine" % [id, only, lit])


## A model made for the look of whole dots stands there in the older one's place and nowhere else, on the ground that one has: what it stands in the way of is the same.
func _check_remade() -> void:
	for id: StringName in REMADE:
		MapCam.use(MapCam.OLD)
		var was: ArrayMesh = Solids3D.mesh(id, "props")
		MapCam.use(MapCam.MA)
		var is_now: ArrayMesh = Solids3D.mesh(id, "props")
		if not check(was != null and is_now != null and was != is_now, "%s: two models" % id):
			continue
		var a: AABB = was.get_aabb()
		var b: AABB = is_now.get_aabb()
		check(b.position.x > a.position.x - 0.1 and b.end.x < a.end.x + 0.1 and b.position.z > a.position.z - 0.1 and b.end.z < a.end.z + 0.1, "%s: %s on the ground of %s" % [id, b, a])
		check_between(b.end.y, 0.6 * a.end.y, a.end.y, "%s: no higher" % id)
		check_between(b.position.y, -0.1, 0.0, "%s: it stands on the ground or a root of it in that" % id)
	MapCam.use(MapCam.MA)
	check_between(Solids3D.mesh(&"anvil", "props").get_aabb().end.y * MapCam.now.model().y / Ground3D.PX, FixtureView.anvil_top().y - 1.0, FixtureView.anvil_top().y + 1.0, "the hammer's sparks start at the anvil's top")
	MapCam.use(MapCam.OLD)


## Stones painted anew are as light as they were and of the same colour, piece by piece: only what was four dots wide is one.
func _check_painted() -> void:
	var old: Image = LightGen.to_rgba8((load("res://art/hd2d/props.png") as Texture2D).get_image())
	var now: Image = LightGen.to_rgba8((load("res://art/hd2d/props_fine.png") as Texture2D).get_image())
	for id: StringName in PAINTED:
		var seen: Dictionary[Rect2i, bool] = {}
		var worst: float = 0.0
		var anew: int = 0
		for r: Rect2i in _patches(id, old.get_size()):
			if seen.has(r):
				continue
			seen[r] = true
			var was: Vector3 = Vector3.ZERO
			var is_now: Vector3 = Vector3.ZERO
			for y: int in range(r.position.y, r.end.y):
				for x: int in range(r.position.x, r.end.x):
					var c: Color = old.get_pixel(x, y)
					var d: Color = now.get_pixel(x * TIMES + (x * 3 + y) % TIMES, y * TIMES + (y * 3 + x) % TIMES)
					was += Vector3(c.r, c.g, c.b) * c.a
					is_now += Vector3(d.r, d.g, d.b) * d.a
					anew += int(c != d)
			if r.get_area() >= 32:
				worst = maxf(worst, (was - is_now).abs()[(was - is_now).abs().max_axis_index()] / r.get_area())
		check(anew > 200, "%s is painted anew (%d)" % [id, anew])
		check_between(worst, 0.0, 0.2, "%s: each piece has about the tone it had" % id)


## Where each triangle of model `id` has its picture (px of the older sheet).
func _patches(id: StringName, sheet: Vector2i) -> Array[Rect2i]:
	var arr: Array = Solids3D.mesh(String(id), "props").surface_get_arrays(0)
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var out: Array[Rect2i] = []
	for i: int in range(0, index.size(), 3):
		var r: Rect2 = Rect2(uv[index[i]] * Vector2(sheet), Vector2.ZERO).expand(uv[index[i + 1]] * Vector2(sheet)).expand(uv[index[i + 2]] * Vector2(sheet))
		var from: Vector2i = Vector2i((r.position + Vector2(0.01, 0.01)).floor())
		out.append(Rect2i(from, Vector2i((r.end - Vector2(0.01, 0.01)).ceil()) - from))
	return out


## Four times as large, and each dot of a px has the colour of it or of one beside it: the picture is the same, and so is its outline.
func _check_same(was: String, now: String) -> void:
	var a: Image = LightGen.to_rgba8((load(was) as Texture2D).get_image())
	var b: Image = LightGen.to_rgba8((load(now) as Texture2D).get_image())
	if not check_eq(b.get_size(), a.get_size() * TIMES, "%s: its size" % now.get_file()):
		return
	var shown: BitMap = BitMap.new()  # what a model shows that has no picture of its own for that size
	shown.create(a.get_size())
	if was.ends_with("props.png"):
		var meshes: Dictionary = Solids3D.info("props")["meshes"]
		for id: Variant in meshes:
			if not StringName(str(id)) in DRAWN + PAINTED and not str(id).ends_with(Solids3D.OF_DOTS):
				for r: Rect2i in _patches(StringName(str(id)), a.get_size()):
					shown.set_bit_rect(r.intersection(Rect2i(Vector2i.ZERO, a.get_size())), true)
	else:
		shown.set_bit_rect(Rect2i(Vector2i.ZERO, a.get_size()), true)
	var odd: int = 0
	var other: int = 0
	var cut: int = 0
	for y: int in range(1, a.get_height() - 1):
		for x: int in range((y * 3) % 7 + 1, a.get_width() - 1, 7):
			if not shown.get_bit(x, y):
				continue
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


## The walls' rows: nothing of them is to be seen through but an open door, and their stones go on from tile to tile.
func _check_walls() -> void:
	var img: Image = LightGen.to_rgba8((load(Walls3D.FINE) as Texture2D).get_image())
	var t: int = Config.TILE * TIMES
	var tall: int = BuildView.FACE_SIZE.y * TIMES
	for whole: Rect2i in [Rect2i(0, 0, 16 * t, 6 * t), Rect2i(0, BuildView.FABLE_FACES_Y * TIMES, 12 * t, tall), Rect2i(0, BuildView.DOORS_Y * TIMES, 4 * t, tall),
		Rect2i(0, BuildView.FLOORS_Y * TIMES, 16 * t, 16 * t)] as Array[Rect2i]:
		check(img.get_region(whole).detect_alpha() == Image.ALPHA_NONE, "%s is whole" % whole)
	for i: int in 4:
		check(img.get_region(Rect2i((4 + i) * t + t / 2, BuildView.DOORS_Y * TIMES, t / 4, tall)).is_invisible(), "door %d: open" % i)
	check_eq(img.get_size(), Vector2i(BuildView.sheet().get_size()) * TIMES, "four of its dots are one of the old sheet's")
	var middle: int = BuildView.Face.MIDDLE * BuildView.FABLE_PHASES.x * t
	var jump: float = 0.0
	var usual: float = 0.0
	for y: int in tall:
		for k: int in BuildView.FABLE_PHASES.x:
			var at: int = middle + k * t
			var next: int = middle + (k + 1) % BuildView.FABLE_PHASES.x * t
			jump += absf(img.get_pixel(at + t - 1, BuildView.FABLE_FACES_Y * TIMES + y).v - img.get_pixel(next, BuildView.FABLE_FACES_Y * TIMES + y).v)
			usual += absf(img.get_pixel(at + t / 2, BuildView.FABLE_FACES_Y * TIMES + y).v - img.get_pixel(at + t / 2 + 1, BuildView.FABLE_FACES_Y * TIMES + y).v)
	check(jump < usual * 2.0 + 3.0, "no seam between two tiles of a face (%.1f, within one %.1f)" % [jump, usual])
	# a side in the turned look: a px of its sheet is a px of its length
	MapCam.use(MapCam.MA)
	for east: bool in [false, true]:
		var w: Walls3D = Walls3D.new()
		w._side(east, 1.0, Rect2(16.0, 44.0, 16.0, 36.0), Vector2(0.0, 1.5), BuildView.FABLE_FACES_Y, Walls3D.HEIGHT)
		var long: float = 0.0
		for i: int in range(0, w._pos.size(), 6):
			var wide: float = absf(w._pos[i].z - w._pos[i + 1].z) / Ground3D.PX * Ground3D.A
			long += wide
			check(absf((w._uv[i + 1].x - w._uv[i].x) * BuildView.sheet().get_width() - wide) < 0.5, "a side's stones are as broad as the face's (%s)" % wide)
			check((w._pos[i].z > w._pos[i + 1].z) == east, "and the right way round")
		check(is_equal_approx(long, 36.0) and w._pos.size() == 18, "all along it, a piece for each tile (%s)" % long)
		# as seen from outside the next tile's stones go on where one's end
		for i: int in range(0, w._pos.size(), 6):
			for k: int in range(0, w._pos.size(), 6):
				if absf(w._pos[i + 1].z - w._pos[k].z) < 0.001:  # k lies to the right of i
					var ends: float = (w._uv[i + 1].x * BuildView.sheet().get_width() + Walls3D.CUT) / Config.TILE
					var starts: float = (w._uv[k].x * BuildView.sheet().get_width() - Walls3D.CUT) / Config.TILE
					var first: int = BuildView.Face.MIDDLE * BuildView.FABLE_PHASES.x
					check_eq(posmod(roundi(ends) - first, BuildView.FABLE_PHASES.x), roundi(starts) - first, "a side's tiles are in order (%s: %.2f, %.2f)" % [east, ends, starts])
		w.free()
	# where grass grows before a wall it stands at its foot, in front of the stone and lit as the ground is; gone with it
	var data: WorldData = WorldData.new(Vector2i(8, 8))
	data.map_id = Config.MAP_SURFACE
	var builds: BuildView = BuildView.new()
	builds.data = data
	var made: Walls3D = Walls3D.new()
	made.builds = builds
	made._grass(Vector2i(3, 5), 3, Vector3(3.0, 0.0, 5.0), Vector3(4.0, 0.0, 5.0), 0.0, Config.TILE)
	check(made._lawn[Vector2i(3, 5)] and made._pos.size() == 6 and made._nrm[0] == Vector3.UP, "grass at its foot")
	made.follow(1)
	check(made._lawn.has(Vector2i(3, 5)), "it stays while it grows there")
	data.set_value(WorldData.Layer.FLOOR, Vector2i(3, 5), Terrain.ASH)
	made.follow(1)
	check(made._lawn.has(Vector2i(3, 5)), "nobody looks while the world is the same")
	made.follow(2)
	check(not made._lawn.has(Vector2i(3, 5)), "burnt: the wall is made anew without it")
	var edge: Vector2i = Vector2i(3, Config.GROUND_QUADRANT + 1)  # a wall two tiles up is in the square above
	made._lawn[edge] = not Walls3D.grows(data, edge)
	made._parts[Vector2i.ZERO] = MeshInstance3D.new()
	made.add_child(made._parts[Vector2i.ZERO])
	made.follow(3)
	check(made._parts.is_empty(), "the square its wall is in is the one made anew")
	made._grass(Vector2i(3, 5), 3, Vector3(3.0, 0.0, 5.0), Vector3(4.0, 0.0, 5.0), 0.0, Config.TILE)
	check(made._pos.is_empty() and not made._lawn[Vector2i(3, 5)], "none on burnt land")
	# a wall, a door and an open one on flat land: which tiles their grass is on
	data = WorldData.new(Vector2i(20, 12))
	data.map_id = Config.MAP_SURFACE
	builds.data = data
	made.ground = Ground3D.new()
	made._lawn.clear()
	made._pos.clear()
	var kinds: Array[int] = [Walls.KIND_STONE, Walls.KIND_DOOR, Walls.KIND_DOOR_OPEN]
	for x: int in 3:
		data.set_value(WorldData.Layer.WALL, Vector2i(4 + x * 4, 3), Walls.pack(kinds[x], 0))
		made._wall(Vector2i(4 + x * 4, 3))
	var at: Array[Vector2i] = []
	at.assign(made._lawn.keys())
	at.sort()
	check_eq(at, [Vector2i(4, 5), Vector2i(5, 3), Vector2i(5, 4), Vector2i(9, 3), Vector2i(9, 4)] as Array[Vector2i], "before the face and east of it, none on a doorstep")
	made.free()
	builds.free()
	MapCam.use(MapCam.OLD)
