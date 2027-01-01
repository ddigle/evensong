class_name Crumbs3D
extends MultiMeshInstance3D
## View only: the dust that trickles down where the first dungeon's roof is loose (LooseRoof), all the time, so that one sees it before anything falls
## (crumbs.gdshader moves it by TIME). What already lies there is the ground's (LooseRoofView), or in whole dots Burst3D's (LIES).

## How many of each kind the shader knows: the thread's grains, those of the two beside it, the puff's, stones.
const GRAINS: Array[int] = [22, 9, 9, 10, 3]
const FINE: Array[int] = [190, 44, 44, 36, 4]  ## PROVISIONAL (by eye): where the picture is of whole dots (MapCam.dotted)

static var _shapes: Dictionary[bool, ArrayMesh] = {}

var sites: Array[Vector2i] = []
var _data: WorldData
var _ground: Ground3D


func _init() -> void:
	name = &"Crumbs3D"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func setup(data: WorldData, ground: Ground3D) -> void:
	_data = data
	_ground = ground
	sites = LooseRoofView.sites(data)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = shape(MapCam.now.dotted)
	mm.instance_count = sites.size()
	multimesh = mm
	follow()


## Something may have been built there, or it came down (`roof`; null: nothing ever does).
func follow(roof: LooseRoof = null, flat: Flat3D = null) -> void:
	if flat != null:
		var m: ShaderMaterial = multimesh.mesh.surface_get_material(0)
		m.set_shader_parameter(&"signs", flat.signs.get_texture())
		m.set_shader_parameter(&"flat_at", flat.corner)
		m.set_shader_parameter(&"flat_size", Vector2(flat.size))
	var n: int = 0
	for c: Vector2i in sites:
		if LooseRoof.bare(_data, c) and (roof == null or roof.age(c) < 0):  # while it comes down the stones and their circle tell it
			multimesh.set_instance_transform(n, Transform3D(Basis.IDENTITY, _ground.at(LooseRoof.middle(c), 0.0)))
			multimesh.set_instance_custom_data(n, Color(absi(hash(c)) % 1000 / 1000.0, 0.0, 0.0))
			n += 1
	multimesh.visible_instance_count = n


## A square for each grain, whose corners the shader puts where it is. `fine`: of whole dots.
static func shape(fine: bool) -> ArrayMesh:
	if _shapes.has(fine):
		return _shapes[fine]
	var many: Array[int] = FINE if fine else GRAINS
	var pos: PackedVector3Array = []
	var uv: PackedVector2Array = []
	var uv2: PackedVector2Array = []
	for kind: int in many.size():
		for i: int in many[kind]:
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)] as Array[Vector2]:
				pos.append(Vector3.ZERO)
				uv.append(k * 0.5)
				uv2.append(Vector2(float(i) / many[kind], kind))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	var out: ArrayMesh = ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.custom_aabb = AABB(Vector3(-1.2, -0.1, -1.2), Vector3(2.4, 6.0, 2.4))
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = View3D.shader("res://view3d/crumbs.gdshader")
	out.surface_set_material(0, m)
	_shapes[fine] = out
	return out
