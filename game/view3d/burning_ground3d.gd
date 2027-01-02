class_name BurningGround3D
extends Node3D
## View only, through a camera whose picture is of whole dots (MapCam.dotted): the ground a firebomb left burning. The flat game draws its flames lying on the
## map; turned by 45 degrees they were a slanted mat. Here what lies there is what burnt: black earth with embers in it, its rim aglow exactly as far as it
## hurts (Arena.Fire.radius), and the red light round it. The flames stand on that (burning_flames.gdshader), all within the rim.
## Neither writes a depth, so a wide dungeon's warnings (DeepWarn) are drawn over them, and where the flat ones are (Flat3D.signs) nothing of this is.

const MOST: int = 48  ## fires at once: more than a fight has (an elite's ring is of eight, and three of those may burn beside what else was thrown)
const UP: float = 0.03  ## over the ground (units): under AimMark3D and the warnings
const LIGHT_PX: float = 6.0  ## how far past the rim its light goes. PROVISIONAL (by eye), and so are the flames
const CELL_PX: float = 4.0  ## how fine the black earth follows the ground (Ground3D's own step): a bank's foot and a stair cut through one flat sheet
## Rings of flames: how many, how far out (share of the radius), how high (dots, of which a px has 4).
const FLAMES: Array[Vector3] = [Vector3(1, 0.0, 44), Vector3(4, 0.42, 38), Vector3(7, 0.8, 29)]
## The flames' light in a wide dungeon, and on the surface: there the trees' shade is laid over the whole picture (town/pools.gdshader: 0.55, 0.78, 0.92 of it
## at the most), and made a grey ghost of a flame.
## The same where the lava ran over: the first are of how far it is from the pool's shore to the rim.
const FLAMES_ASHORE: Array[Vector3] = [Vector3(9, 0.3, 40), Vector3(13, 0.78, 31)]
const HOT: Vector3 = Vector3(1.3, 1.3, 1.3)
const HOT_ABOVE: Vector3 = Vector3(2.0, 1.3, 0.9)
const COMES: float = 6.0  ## ticks till it is all there
const LOW: float = 0.25  ## of their height above the least: how the flames of one burn that a third dungeon's weapon struck (Arena._quell). PROVISIONAL (by eye)
const GOES: float = 60.0  ## ticks before its end from which its flames sink; the rim stays: it hurts to the last

var earth: Node3D
var flames: MultiMeshInstance3D
var _ground: Ground3D
var _data: WorldData
var _look: ShaderMaterial  # the earth's
var _cloths: Dictionary[int, MeshInstance3D] = {}  # by the fire's id: it does not move
var _lava: Array[Vector3] = []  # the map's pools of it


func setup(data: WorldData, ground: Ground3D) -> void:
	_data = data
	_ground = ground
	_lava = DungeonGen.lava_pools(data) if data.map_id == Config.MAP_DUNGEON3 else [] as Array[Vector3]
	earth = Node3D.new()
	add_child(earth)
	_look = ShaderMaterial.new()
	_look.shader = View3D.shader("res://view3d/burning_ground.gdshader")
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = MOST * maxi(spots(0, 1.0).size(), spots(0, 1.0, 0.5).size())
	mm.visible_instance_count = 0
	flames = MultiMeshInstance3D.new()
	flames.multimesh = mm
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = View3D.shader("res://view3d/burning_flames.gdshader")
	flames.material_override = look
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flames.custom_aabb = AABB(Vector3(-1000.0, -10.0, -1000.0), Vector3(3000.0, 60.0, 3000.0))
	flames.visible = false
	add_child(flames)
	look.set_shader_parameter(&"hot", HOT_ABOVE if data.map_id == Config.MAP_SURFACE else HOT)
	look.render_priority = 1  # on the earth, whatever the order they are sorted in; the warnings (DeepWarn) after both


## The `ground` up to `half` px to each side of `where`, as it lies there, looking as `look` has it: x, z and UV along it.
static func cloth(ground: Ground3D, where: Vector2, half: float, look: Material) -> MeshInstance3D:
	var n: int = ceili(half * 2.0 / CELL_PX)
	var middle: Vector3 = ground.at(where)
	var at: PackedVector3Array = []
	var uv: PackedVector2Array = []
	var index: PackedInt32Array = []
	for y: int in n + 1:
		for x: int in n + 1:
			var u: Vector2 = Vector2(x, y) / n
			at.append(ground.at(where + (u - Vector2(0.5, 0.5)) * 2.0 * half) - middle)
			uv.append(u)
			if x < n and y < n:
				var o: int = y * (n + 1) + x
				index.append_array([o, o + 1, o + n + 1, o + 1, o + n + 2, o + n + 1])
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = at
	parts[Mesh.ARRAY_TEX_UV] = uv
	parts[Mesh.ARRAY_INDEX] = index
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = look
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = middle + Vector3(0.0, UP, 0.0)
	return m


## `a`: the fight on the map shown (null: none).
func follow(a: Arena, flat: Flat3D) -> void:
	var fires: Array[Arena.Fire] = []
	if a != null and MapCam.now.dotted:
		fires = a.fires.slice(-MOST)
	earth.visible = not fires.is_empty()
	flames.visible = earth.visible
	var burn: Dictionary[int, bool] = {}
	for f: Arena.Fire in fires:
		burn[f.id] = true
	for id: int in _cloths.keys():
		if not burn.has(id):
			_cloths[id].queue_free()
			_cloths.erase(id)
	if fires.is_empty():
		return
	flat.tell_signs([_look, flames.material_override] as Array[ShaderMaterial])
	var tongues: Array[Vector4] = []  # x, y: where (world px); z: its phase; w: how high (dots)
	for f: Arena.Fire in fires:
		var there: float = clampf((f.age + 1.0) / COMES, 0.0, 1.0)
		var left: float = minf(clampf((f.ticks - f.age) / GOES, 0.0, 1.0), LOW if f.quelled else 1.0)
		if not _cloths.has(f.id):
			_cloths[f.id] = cloth(_ground, f.pos, f.radius + LIGHT_PX, _look)
			_cloths[f.id].set_instance_shader_parameter(&"hole", lava_in(f))
			earth.add_child(_cloths[f.id])
		_cloths[f.id].set_instance_shader_parameter(&"own", Vector4(phase(f.id), f.radius, there * lerpf(0.55, 1.0, left), 1.0 if HereticKindsView._under_feet(f) else 0.0))
		for s: Vector4 in spots(f.id, f.radius, lava_in(f)):
			var at: Vector2 = f.pos + Vector2(s.x, s.y)
			var c: Vector2i = Aim.cell_of(at)
			if _data.in_bounds(c) and not Walls.blocks(_data, c):
				tongues.append(Vector4(at.x, at.y, s.z, s.w * there * lerpf(0.45, 1.0, left)))
	tongues.sort_custom(func(p: Vector4, q: Vector4) -> bool: return near(p) < near(q))  # what is nearer over what is behind it
	for i: int in tongues.size():
		var t: Vector4 = tongues[i]
		flames.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, _ground.at(Vector2(t.x, t.y))))
		flames.multimesh.set_instance_custom_data(i, Color(t.z, t.w, 0.0, 0.0))
	flames.multimesh.visible_instance_count = tongues.size()


## How far down the picture a place on the ground is.
static func near(p: Vector4) -> float:
	return Vector2(p.x, p.y).rotated(MapCam.now.yaw).y


static func phase(id: int) -> float:
	return fposmod(id * 0.61803, 1.0)


## How far from its middle fire `f` is lava (px; 0: it is none that ran over).
func lava_in(f: Arena.Fire) -> float:
	for p: Vector3 in _lava:
		if f.pos.distance_squared_to(Vector2(p.x, p.y)) < 1.0:
			return p.z
	return 0.0


## Where the flames of fire `id` stand, of `radius` px: x, y from its middle, z a phase, w how high (dots). None of them the like of another's. `hole`: so far
## from its middle none (lava_in).
static func spots(id: int, radius: float, hole: float = 0.0) -> Array[Vector4]:
	var out: Array[Vector4] = []
	for ring: Vector3 in FLAMES if hole <= 0.0 else FLAMES_ASHORE:
		for i: int in int(ring.x):
			var odd: float = fposmod(sin(id * 12.9898 + i * 78.233 + ring.y * 37.719) * 43758.5453, 1.0)
			var a: float = TAU * (i + 0.5 * odd) / ring.x + phase(id) * TAU
			var p: Vector2 = Vector2.from_angle(a) * (hole + (radius - hole) * (ring.y + 0.08 * (odd - 0.5)))
			out.append(Vector4(p.x, p.y, odd, roundf(ring.z * lerpf(0.8, 1.15, fposmod(odd * 7.0, 1.0)))))
	return out
