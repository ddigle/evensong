extends SceneTree
## R112: makes the river village's scene (art/river_village/town/town.scn, Town3D) cheaper to draw without another look: what lies all over the
## village in one piece is cut into squares, so that only those that are seen, or throw a shadow into what is seen, are drawn; of the low
## plants only the taller ones throw a shadow; and of the leaves that stand there only for a tree's shadow every third is enough, a little larger. To be run once on every scene that comes from the program that makes the village's art:
##   godot --headless --path game --script res://tools/thin_town.gd            (what is done already on a scene is left as it is)
##   ... -- --into=<file>                                                       writes it there instead
## And on the cells where a player may put down his own things (the green, the store yard) it leaves a lawn: no flowers or bushes there, which stood through them.
## Nothing else changes: every piece keeps its material, its metadata (Town3D goes by them) and its place.

const DONE: StringName = &"thinned"
const MOWN: StringName = &"mown"  # for who looks at it: it is mown anew each time, for the cells may have changed
## PROVISIONAL (chosen blind by two, 12-30): what stays of the lawn, up to so many dots high, and of the flowers.
const LAWN: float = 9.0
const HEADS: float = 6.0
const PETALS: float = 0.08  # so much of it in petals: it is a flower
## PROVISIONAL (by the counts at the nine places: smaller ones save little more and cost draws): a square's side (units).
const LEAVES: float = 12.0
const SHADE: float = 10.0
const LOW: float = 14.0
const SOLID: float = 18.0
## A mesh smaller than this, or with fewer triangles, stays whole.
const WIDE: float = 20.0
const MANY: int = 3000
## PROVISIONAL (by eye): plants from this height on (dots, 32 to a unit) throw a shadow.
const CASTS: float = 12.0
const DOTS: float = 32.0
## PROVISIONAL (by eye): of the leaves that only throw shadows one in so many stays, so much larger.
const FEWER: int = 3
const LARGER: float = 1.4
## What a card may reach past its place: the wind's sway and what leans to the camera (units).
const SPARE: float = 1.0
const STRIDE: int = 20  # a MultiMesh's row: 12 of its place, 4 of its colour, 4 of its own

## Their look lies in their corners' colours, which a coarser mesh loses: the soft shade on the ground jumped as he walked by. Whole they were never drawn coarser.
const FINE: PackedStringArray = ["under.gdshader"]

var _cut: Dictionary[Mesh, Array] = {}


func _init() -> void:
	var from: String = Town3D.SCENE
	var into: String = ProjectSettings.globalize_path(from)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--into="):
			into = a.trim_prefix("--into=")
	var scene: Node3D = (load(from) as PackedScene).instantiate() as Node3D
	var was: int = scene.get_child_count()
	var gone: int = 0
	var open: Dictionary[Vector2i, bool] = open_cells()
	for n: Node in scene.get_children():
		if n is MultiMeshInstance3D and _shader(n as MultiMeshInstance3D) == "plants.gdshader":
			gone += mow(n as MultiMeshInstance3D, open)
	if scene.has_meta(DONE) and gone == 0:
		print("EVENSONG_THIN nothing to do: %s is thinned and mown" % from)
		quit()
		return
	if not scene.has_meta(DONE):
		for n: Node in scene.get_children():
			if n is MultiMeshInstance3D:
				_sow(scene, n as MultiMeshInstance3D)
			elif n is MeshInstance3D:
				_carve(scene, n as MeshInstance3D)
	scene.set_meta(MOWN, true)
	scene.set_meta(DONE, true)
	for n: Node in scene.get_children():
		n.owner = scene
	var pack: PackedScene = PackedScene.new()
	var err: Error = pack.pack(scene)
	if err == OK:
		err = ResourceSaver.save(pack, into, ResourceSaver.FLAG_COMPRESS)
	print("EVENSONG_THIN %s: %d pieces, now %d; %d plants mown (%s)" % [into, was, scene.get_child_count(), gone, error_string(err)])
	scene.free()
	quit(0 if err == OK else 1)


## The village's cells that are nothing: there one may put things down.
static func open_cells() -> Dictionary[Vector2i, bool]:
	var l: Village.Layout = Village.layout(Village.Kind.RIVER)
	var out: Dictionary[Vector2i, bool] = {}
	for y: int in l.size.y:
		for x: int in l.size.x:
			var c: Vector2i = Vector2i(x, y)
			if not (l.solid_at.has(c) or l.fine.has(c) or l.under.has(c) or l.floor_cells.has(c) or l.soil.has(c)):
				out[c] = true
	return out


## Takes from `n` what stands on the cells `open` and reaches higher over the ground than a lawn (a flower on a bush too); how many.
static func mow(n: MultiMeshInstance3D, open: Dictionary[Vector2i, bool]) -> int:
	var all: MultiMesh = n.multimesh
	if not all.use_colors or not all.use_custom_data:
		return 0
	var land: VillageLand = Village.layout(Village.Kind.RIVER).land
	var mid: Vector2 = land.middle + Vector2(0.5, 0.5)
	var sheet: Texture2D = (n.material_override as ShaderMaterial).get_shader_parameter(&"atlas")
	var atlas: Image = sheet.get_image()
	if atlas.is_compressed():
		atlas.decompress()
	var rows: PackedFloat32Array = all.buffer
	var stay: PackedFloat32Array = []
	for i: int in all.instance_count:
		var row: PackedFloat32Array = rows.slice(i * STRIDE, (i + 1) * STRIDE)
		var at: Vector3 = n.transform * Vector3(row[3], row[7], row[11])
		var on: Vector2 = Vector2(at.x, at.z) + mid
		if open.has(Vector2i(on.floor())):
			var size: Vector2i = Vector2i(roundi(Vector3(row[0], row[4], row[8]).length() * DOTS), roundi(Vector3(row[1], row[5], row[9]).length() * DOTS))
			var top: int = size.y + maxi(roundi((at.y - land.height_at(on * Config.TILE)) * DOTS), 0)
			if top > HEADS and (top > LAWN or _flowers(atlas, Rect2i(Vector2i(int(absf(row[16])), int(row[17])), size))):
				continue
		stay.append_array(row)
	var left: int = stay.size() / STRIDE
	var gone: int = all.instance_count - left
	if gone > 0:
		all.instance_count = 0
		all.instance_count = left
		if left > 0:
			all.buffer = stay
	return gone


## Whether what `r` of the atlas shows has petals: its green says which row of colours a dot takes, as plants.gdshader reads it.
static func _flowers(atlas: Image, r: Rect2i) -> bool:
	var dots: int = 0
	var petals: int = 0
	var in_it: Rect2i = r.intersection(Rect2i(Vector2i.ZERO, atlas.get_size()))
	for y: int in range(in_it.position.y, in_it.end.y):
		for x: int in range(in_it.position.x, in_it.end.x):
			var c: Color = atlas.get_pixel(x, y)
			if c.a > 0.5:
				dots += 1
				petals += int(not (c.g8 <= 63 or c.g8 >= 186 and c.g8 <= 200 or c.g8 >= 232))
	return petals > PETALS * dots


## `n` cut into one for each square that has some of it.
func _sow(scene: Node3D, n: MultiMeshInstance3D) -> void:
	var all: MultiMesh = n.multimesh
	if all.instance_count < 1000 or not all.use_colors or not all.use_custom_data:
		return
	var leaves: bool = _shader(n) == "leaf.gdshader"
	var shade: bool = leaves and n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var side: float = LOW if not leaves else SHADE if shade else LEAVES
	var sown: bool = not leaves and n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var rows: PackedFloat32Array = all.buffer
	var by: Dictionary[Vector3i, PackedFloat32Array] = {}
	var box: Dictionary[Vector3i, AABB] = {}
	for i: int in range(0, all.instance_count, FEWER if shade else 1):
		var row: PackedFloat32Array = rows.slice(i * STRIDE, (i + 1) * STRIDE)
		if shade:
			row[0] *= LARGER
			row[5] *= LARGER
		var at: Vector3 = Vector3(row[3], row[7], row[11])
		var wide: float = absf(row[0]) if leaves else Vector3(row[0], row[4], row[8]).length()  # a leaf's other numbers are no axes (its shader)
		var high: float = absf(row[5]) if leaves else Vector3(row[1], row[5], row[9]).length()
		var reach: Vector3 = Vector3.ONE * (maxf(wide, high) * _size(all.mesh) + SPARE)
		var mine: AABB = AABB(at - reach, reach * 2.0)
		for part: int in 2 if sown and high * DOTS >= CASTS else 1:  # those that throw one stand a second time, only for that: the seen ones keep their order
			var c: Vector3i = Vector3i(floori(at.x / side), part, floori(at.z / side))
			if by.has(c):
				by[c].append_array(row)
				box[c] = box[c].merge(mine)
			else:
				by[c] = row.duplicate()
				box[c] = mine
	for c: Vector3i in by:
		var m: MultiMesh = MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.use_custom_data = true
		m.mesh = all.mesh
		m.instance_count = by[c].size() / STRIDE
		m.buffer = by[c]
		var one: MultiMeshInstance3D = n.duplicate() as MultiMeshInstance3D
		one.multimesh = m
		one.custom_aabb = box[c]
		if one.visibility_range_end > 0.0:  # counted from its middle: a square is not to go while some of it is still in the picture (it reaches 49 units)
			one.visibility_range_end += side
		if sown:
			one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if c.y == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_put(scene, n, one)
	n.free()


## How far a card's corners lie from its place at size 1.
func _size(m: Mesh) -> float:
	return m.get_aabb().size.length() if m != null else 1.0


## `n` cut into one for each square, if it is wide.
func _carve(scene: Node3D, n: MeshInstance3D) -> void:
	var m: ArrayMesh = n.mesh as ArrayMesh
	if m == null or m.get_surface_count() != 1 or _shader(n).is_empty():
		return
	var box: Vector3 = m.get_aabb().size
	if maxf(box.x, box.z) < WIDE or m.surface_get_array_index_len(0) < MANY * 3:
		return
	if not _cut.has(m):
		_cut[m] = _pieces(m, not FINE.has(_shader(n)))
	for part: ArrayMesh in _cut[m]:
		var one: MeshInstance3D = n.duplicate() as MeshInstance3D
		one.mesh = part
		_put(scene, n, one)
	n.free()


func _pieces(m: ArrayMesh, coarser: bool) -> Array[ArrayMesh]:
	var all: Array = m.surface_get_arrays(0)
	var at: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = all[Mesh.ARRAY_INDEX]
	var by: Dictionary[Vector2i, PackedInt32Array] = {}
	for t: int in range(0, index.size(), 3):
		var mid: Vector3 = (at[index[t]] + at[index[t + 1]] + at[index[t + 2]]) / 3.0
		var c: Vector2i = Vector2i(floori(mid.x / SOLID), floori(mid.z / SOLID))
		if not by.has(c):
			by[c] = PackedInt32Array()
		by[c].append_array(index.slice(t, t + 3))
	var out: Array[ArrayMesh] = []
	for c: Vector2i in by:
		out.append(_part(m, all, by[c], coarser))
	return out


## The triangles `index` of `m` as a mesh of its own; `coarser`: with coarser ones for farther off as the whole had.
func _part(m: ArrayMesh, all: Array, index: PackedInt32Array, coarser: bool) -> ArrayMesh:
	var now: Dictionary[int, int] = {}
	var old: PackedInt32Array = []
	var ix: PackedInt32Array = []
	for i: int in index:
		if not now.has(i):
			now[i] = old.size()
			old.append(i)
		ix.append(now[i])
	var at: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
	var count: int = at.size()
	var part: Array = []
	part.resize(Mesh.ARRAY_MAX)
	for k: int in Mesh.ARRAY_INDEX:
		if all[k] != null:
			part[k] = _some(all[k], old, count)
	part[Mesh.ARRAY_INDEX] = ix
	var shape: ImporterMesh = ImporterMesh.new()
	shape.add_surface(Mesh.PRIMITIVE_TRIANGLES, part, [], {}, null, "", m.surface_get_format(0) & ~Mesh.ARRAY_FORMAT_INDEX)
	if coarser:
		shape.generate_lods(60.0, 25.0, [])
	return shape.get_mesh()


## Of an array of a mesh of `count` corners what belongs to the corners `old`.
func _some(from: Variant, old: PackedInt32Array, count: int) -> Variant:
	var out: Variant = type_convert([], typeof(from))
	@warning_ignore("unsafe_method_access")
	var per: int = from.size() / count
	for i: int in old:
		@warning_ignore("unsafe_method_access")
		out.append_array(from.slice(i * per, (i + 1) * per))
	return out


func _shader(n: GeometryInstance3D) -> String:
	var m: ShaderMaterial = n.material_override as ShaderMaterial
	return m.shader.resource_path.get_file() if m != null else ""


## `one` beside `n`, in its order.
func _put(scene: Node3D, n: Node3D, one: Node3D) -> void:
	scene.add_child(one, true)
	scene.move_child(one, n.get_index())
