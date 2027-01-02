extends "res://tests/base_test.gd"
## Ready3D: what a fight draws for the first time is made ready before. Each shader of the game is in one of its lists (a new one is one line there), and what it is
## made ready on has of each corner just what the real thing has: the engine makes another one ready for another kind. (Whether the picture still stands is
## asked of a window: tools/desk-check/first_use.)


func run() -> Array[String]:
	_check_lists()
	_check_kinds()
	_check_made()
	return failures


func _check_lists() -> void:
	var has: PackedStringArray = PackedStringArray(Ready3D.ON.keys() + Ready3D.FLAT.keys()) + Ready3D.THERE
	var files: PackedStringArray = _shaders_under("res://")
	check(files.size() > 60, "found the game's shaders (%d)" % files.size())
	for path: String in files:
		var all: bool = Array(Ready3D.THERE_ALL).any(func(dir: String) -> bool: return path.begins_with(dir))
		check_eq(has.count(path) + int(all), 1, "%s is one line in Ready3D: in ON or FLAT if it comes only as something happens, else in THERE" % path)
	for path: String in has:
		check(files.has(path), "%s is there" % path)


static func _shaders_under(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gdshader"):
			out.append(dir.path_join(file))
	for sub: String in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			out.append_array(_shaders_under(dir.path_join(sub)))
	return out


func _check_kinds() -> void:
	var ground: Ground3D = Ground3D.new()
	var rite: Rite3D = Rite3D.new()
	rite.ground = ground
	var strip: MeshInstance3D = Star3D.strip(0.0)
	var cloth: MeshInstance3D = BurningGround3D.cloth(ground, Vector2(64, 64), 20.0, ShaderMaterial.new())
	var over: ArrayMesh = Felled.of(Solids3D.mesh(&"tree_3"), Solids3D.mesh(&"stump")).mesh
	check_eq(_kind(Ready3D.mesh(Ready3D.On.SOLID) as ArrayMesh), _kind(over, 1), "what its cut end has of each corner")
	var real: Dictionary[String, Array] = {
		"a rite's sheet": [Ready3D.On.PLACE, rite._sheet(Vector2(64, 64), 20.0)],
		"fire on the ground": [Ready3D.On.CLOTH, cloth.mesh],
		"a strip": [Ready3D.On.CLOTH, strip.mesh],
		"a card": [Ready3D.On.CARD, Cards3D.unit()],
		"a shield": [Ready3D.On.BUILT, CastScenes.shield_mesh()],
		"a bell": [Ready3D.On.BUILT, CastScenes.bell_mesh()],
		"a tree": [Ready3D.On.SOLID, Solids3D.mesh(&"tree_3")],
		"a tree that goes over": [Ready3D.On.FELLED, over],
	}
	for what: String in real:
		var on: Ready3D.On = real[what][0]
		var mesh: ArrayMesh = real[what][1]
		check_eq(_kind(Ready3D.mesh(on) as ArrayMesh), _kind(mesh), "what %s has of each corner" % what)
	for n: Node in [rite, strip, cloth] as Array[Node]:
		n.free()


## What `m` has of each corner. How they are strung together is no matter.
static func _kind(m: ArrayMesh, surface: int = 0) -> int:
	return m.surface_get_format(surface) & ~Mesh.ARRAY_FORMAT_INDEX


func _check_made() -> void:
	var ready: Ready3D = Ready3D.new()
	add_node(ready)
	var many: int = 3
	for path: String in Ready3D.ON:
		many += Ready3D.ON[path].size()
	check_eq(ready.get_child_count(), many, "one of each, who is seen through, who shows through a roof, and the picture of the flat ones")
	check(not ready.visible, "nobody sees them")
	for n: Node in ready.get_children():
		var one: GeometryInstance3D = n as GeometryInstance3D
		if one != null:
			var m: ShaderMaterial = one.material_override
			check(m.shader != null and (m.shader == Cards3D.clear() or m.shader == Cards3D.through() or m.shader == View3D.shader(m.shader.resource_path)), "%s is the one that stays" % m.shader.resource_path)
	var was: Node = ready.get_child(0)
	ready._process(0.1)
	check(not was.is_queued_for_deletion(), "they are made once")
	View3D.edges_told += 1
	ready._process(0.1)
	check(was.is_queued_for_deletion(), "and anew when the engine has thrown away what it had ready")
	View3D.edges_told -= 1
