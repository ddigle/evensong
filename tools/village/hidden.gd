extends SceneTree
## Which cells of the river village have something of its scene before them in the picture, as today's camera has it (MapCam.LAND) or the turned one (MapCam.MA):
## a house, a stall or a crown that covers more than HIDES of a small animal there, at any of the altar's three stages. Writes game/art/river_village/hidden.json
## (Village.Layout.hidden) with layout.json's hash; test_village_beasts says when that is another. Once the layout or the scene has changed, in game/:
##   Godot --headless --path . --script ../tools/village/hidden.gd
## It takes some ten seconds and needs the scene (art/river_village/town/, which is not in the repository).
## How it counts: rays from points on the animal's card to the camera that follows a player there, through the scene's own triangles. What the shaders place anew
## is placed here as they do it: leaf.gdshader's cards, plants.gdshader's single ones, the depth of what is drawn from its foot (`stand_by`); and card.gdshader's
## NEARER. Left out: the wind, and what gives way for the player (window.gdshaderinc, veil.gdshaderinc), who may be elsewhere.

const SCENE: String = "res://art/river_village/town/town.scn"
const OUT: String = "res://art/river_village/hidden.json"
const HIDES: float = 0.4
const CARD_PX: Vector2 = Vector2(16, 14)
const POINTS: Vector2i = Vector2i(6, 5)
const NEARER: float = 0.5
## The shaders of what hides, and the picture their holes are in ("": none). Lights, smoke, water and shadows hide nothing.
const HIDERS: Dictionary[String, String] = {"house": "atlas", "shed": "atlas", "chapel": "atlas", "chapel_stand": "atlas", "yard": "atlas", "yard_stand": "atlas",
	"altar": "atlas", "plants": "atlas", "sprigs": "atlas", "leaf": "leaves", "wood": "needles", "rock": "", "ground": "", "bank": "", "under": "", "well": "", "cob": ""}

var _holes: Dictionary[Texture2D, Image] = {}
## The triangles, and for each its picture (null: no holes in it), its corners there and, if it is drawn from its foot, where that is and `stand_by` (else w < 0).
var _faces: PackedVector3Array = []
var _uvs: PackedVector2Array = []
var _of: Array[Image] = []
var _stands: PackedVector4Array = []


func _initialize() -> void:
	if not ResourceLoader.exists(SCENE):
		printerr("EVENSONG_HIDDEN no %s here: nothing written" % SCENE)
		quit(1)
		return
	var l: Village.Layout = Village.layout(Village.Kind.RIVER)
	var town: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	var hidden: Dictionary[Vector2i, bool] = {}
	for look: MapCam in [MapCam.LAND, MapCam.MA] as Array[MapCam]:
		MapCam.use(look)
		for tier: int in 3:
			_gather(town, 1 << tier, look)
			var tree: TriangleMesh = TriangleMesh.new()
			tree.create_from_faces(_faces)
			var n: int = 0
			for y: int in l.size.y:
				for x: int in l.size.x:
					var c: Vector2i = Vector2i(x, y)
					var in_house: bool = l.plot_at.has(c) and l.plot_at[c].tier <= tier
					if not l.solid_at.has(c) and not in_house and _seen(tree, l, c, look) < 1.0 - HIDES:
						hidden[c] = true
						n += 1
			print("EVENSONG_HIDDEN tilt %.1f tier %d: %d triangles, %d cells" % [look.tilt, tier, _of.size(), n])
	town.free()
	var cells: Array[Vector2i] = hidden.keys()
	cells.sort()
	var rows: PackedStringArray = []
	for c: Vector2i in cells:
		rows.append("[%d,%d]" % [c.x, c.y])
	var f: FileAccess = FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string("{\"layout\":\"%s\",\"cells\":[%s]}\n" % [FileAccess.get_md5(l.art + "layout.json"), ",".join(rows)])
	f.close()
	print("EVENSONG_HIDDEN %d cells in all" % cells.size())
	quit()


## How much of an animal on cell `c` is seen (0..1).
func _seen(tree: TriangleMesh, l: Village.Layout, c: Vector2i, look: MapCam) -> float:
	var px: Vector2 = Villagers.feet(c)
	var at: Vector2 = px / Config.TILE - l.land.middle - Vector2(0.5, 0.5)
	var feet: Vector3 = Vector3(at.x, l.land.feet_at(px), at.y)
	var high: float = look.view_of(Vector2(960, 540)).y
	var eye: Vector3 = feet + look.lift(high) + look.back() * look.away(high)
	var free: int = 0
	for y: int in POINTS.y:
		for x: int in POINTS.x:
			var on: Vector2 = Vector2((x + 0.5) / POINTS.x - 0.5, (y + 0.5) / POINTS.y) * CARD_PX * Ground3D.PX
			free += int(_open(tree, feet + look.turned(Vector3(on.x, on.y, 0.0)), eye, look.back()))
	return float(free) / (POINTS.x * POINTS.y)


func _open(tree: TriangleMesh, from: Vector3, eye: Vector3, back: Vector3) -> bool:
	var way: Vector3 = (eye - from).normalized()
	var deep: float = (eye - from).dot(back) - NEARER
	var at: Vector3 = from + way * NEARER / way.dot(back)
	while true:
		var hit: Dictionary = tree.intersect_segment(at, eye)
		if hit.is_empty():
			return true
		var i: int = hit["face_index"]
		var on: Vector3 = hit["position"]
		if _is_there(i, on) and _drawn_deep(i, (eye - on).dot(back), eye, back) < deep:
			return false
		at = on + way * 0.002
	return true


## Whether triangle `i` has no hole at `on`.
func _is_there(i: int, on: Vector3) -> bool:
	if _of[i] == null:
		return true
	var k: Vector3 = Geometry3D.get_triangle_barycentric_coords(on, _faces[i * 3], _faces[i * 3 + 1], _faces[i * 3 + 2])
	var size: Vector2i = _of[i].get_size()
	var p: Vector2i = Vector2i(((_uvs[i * 3] * k.x + _uvs[i * 3 + 1] * k.y + _uvs[i * 3 + 2] * k.z) * Vector2(size)).floor())
	return _of[i].get_pixelv(p.clamp(Vector2i.ZERO, size - Vector2i.ONE)).a > 0.5


func _drawn_deep(i: int, deep: float, eye: Vector3, back: Vector3) -> float:
	var s: Vector4 = _stands[i]
	var from: float = (eye - Vector3(s.x, s.y, s.z)).dot(back) - s.w
	return deep if s.w < 0.0 or deep >= from else from - (from - deep) * 0.04


func _gather(town: Node3D, level: int, look: MapCam) -> void:
	_faces.clear()
	_uvs.clear()
	_of.clear()
	_stands.clear()
	for n: Node in town.get_children():
		var g: GeometryInstance3D = n as GeometryInstance3D
		var levels: int = n.get_meta(&"levels", 7)
		if g == null or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or levels & level == 0:
			continue
		var many: MultiMesh = (n as MultiMeshInstance3D).multimesh if n is MultiMeshInstance3D else null
		var mesh: Mesh = many.mesh if many != null else (n as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			var m: ShaderMaterial = (g.material_override if g.material_override != null else mesh.surface_get_material(s)) as ShaderMaterial
			var kind: String = m.shader.resource_path.get_file().get_basename() if m != null and m.shader != null else ""
			if HIDERS.has(kind):
				_add(g.transform, mesh.surface_get_arrays(s), m, kind, many, look)


func _add(where: Transform3D, a: Array, m: ShaderMaterial, kind: String, many: MultiMesh, look: MapCam) -> void:
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2] if a[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
	var order: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(at.size()))
	uv.resize(at.size())
	var holes: Image = _image(m, HIDERS[kind])
	var by: float = m.get_shader_parameter(&"stand_by") if kind.ends_with("_stand") and m.get_shader_parameter(&"stand_by") != null else 0.0
	var stands: Vector4 = Vector4(where.origin.x, where.origin.y, where.origin.z, by if kind.ends_with("_stand") else -1.0)
	if many == null:
		for i: int in order.size():
			_faces.append(where * at[order[i]])
			_uvs.append(uv[order[i]])
			if i % 3 == 0:  # of a tree only its needles have holes
				_of.append(holes if kind != "wood" or absf(uv2[order[i]].x - 2.0) < 0.5 else null)
				_stands.append(stands)
		return
	var each: PackedFloat32Array = many.buffer  # without a window the engine tells the places only so
	var row: int = each.size() / many.instance_count
	var size: Vector2 = Vector2(holes.get_size()) if holes != null else Vector2.ONE
	for k: int in many.instance_count:
		var r: PackedFloat32Array = each.slice(k * row, (k + 1) * row)
		var own: Vector4 = Vector4(r[-4], r[-3], r[-2], r[-1])
		var one: Transform3D = Transform3D(Vector3(r[0], r[4], r[8]), Vector3(r[1], r[5], r[9]), Vector3(r[2], r[6], r[10]), Vector3(r[3], r[7], r[11]))
		if kind == "leaf":
			_add_leaf(where * one.origin, Vector2(one.basis.x.x, one.basis.y.y), own.x, m, holes, look)
			continue
		var cell: Rect2 = Rect2(Vector2(own.x, own.y) * Vector2(16, 12), Vector2(16, 12))
		var lone: bool = false
		if kind == "plants":
			cell = Rect2(absf(own.x), own.y, roundf(one.basis.x.length() * 32.0), roundf(one.basis.y.length() * 32.0))
			lone = fposmod(own.z, 1.0) < 0.05 and own.x >= 0.0
		for i: int in order.size():
			var p: Vector3 = one.basis * (at[order[i]] - (Vector3.UP if kind == "plants" and own.x < 0.0 else Vector3.ZERO))
			if lone:
				p = look.turned(Vector3(p.x, p.y / (cos(look.angle) if look.dotted else 1.0), 0.0))
			var q: Vector2 = uv[order[i]]
			if kind == "sprigs" and own.z < 0.0:
				q.x = 1.0 - q.x
			_faces.append(where * (one.origin + p))
			_uvs.append((cell.position + q * cell.size) / size)
			if i % 3 == 0:
				_of.append(holes)
				_stands.append(stands)


## A card of a crown, which looks at the camera; `cell`: which of the sheet's, from 128 on the other way round.
func _add_leaf(at: Vector3, big: Vector2, cell: float, m: ShaderMaterial, holes: Image, look: MapCam) -> void:
	var rects: PackedVector4Array = m.get_shader_parameter(&"rects")
	var k: float = fposmod(cell, 256.0)
	var r: Vector4 = rects[int(fposmod(k, 128.0))]
	var side: float = -1.0 if k >= 128.0 else 1.0
	for c: Vector2 in [Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, -0.5)] as Array[Vector2]:
		var o: Vector2 = c * Vector2(r.z, r.w) / 32.0 * big
		_faces.append(at + look.turned(Vector3(o.x, o.y * cos(look.angle), -o.y * sin(look.angle))))
		_uvs.append((Vector2(r.x, r.y) + Vector2(c.x * side + 0.5, 0.5 - c.y) * Vector2(r.z, r.w)) / Vector2(holes.get_size()))
	for i: int in 2:
		_of.append(holes)
		_stands.append(Vector4(0.0, 0.0, 0.0, -1.0))


func _image(m: ShaderMaterial, what: String) -> Image:
	if what.is_empty():
		return null
	var t: Texture2D = m.get_shader_parameter(what)
	if not _holes.has(t):
		var i: Image = t.get_image()
		if i.is_compressed():
			i.decompress()
		_holes[t] = i
	return _holes[t]
