class_name Drips3D
extends MultiMeshInstance3D
## View only: water that gathers in a dungeon's rock and falls, drop by drop, always on the same spots (drip.gdshader does the moving by TIME). The first
## dungeon is a dry burial cave and has few of them, the second one many. Which tiles: by the tile alone, so every player of a session sees the same.
## None in a boss's room, where the floor belongs to the warnings.

## One spot in every so many tiles each way. PROVISIONAL (by eye).
const EVERY: Dictionary[int, int] = {Config.MAP_DUNGEON: 8, Config.MAP_DUNGEON2: 5, Config.MAP_DUNGEON3: 5}
const TRIES: int = 6
## A round lasts this long (s), a damp spot reaches this far (px). PROVISIONAL (by eye).
const ROUND: Vector2 = Vector2(2.2, 6.5)
const REACH: Vector2 = Vector2(4.0, 8.0)
const SPLASHES: int = 4
const OVER: float = 0.35  # px over the floor

static var _shape: ArrayMesh

var spots: Array[Vector2i] = []
var _at: Array[Transform3D] = []
var _shown: Array[bool] = []
var _world: GameWorld
var _next: int = 0


func _init() -> void:
	name = &"Drips3D"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## `room`: the boss's.
func setup(world: GameWorld, room: Rect2i) -> void:
	_world = world
	spots = spots_of(world.data, room)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = shape()
	mm.instance_count = spots.size()
	multimesh = mm
	for i: int in spots.size():
		var h: PackedFloat32Array = _chances(spots[i], world.data.map_id)
		var px: Vector2 = Vector2(spots[i] * Config.TILE) + Vector2(5.0 + 6.0 * h[1], 5.0 + 6.0 * h[2])
		_at.append(Transform3D(Basis.IDENTITY, Vector3(px.x, OVER, px.y / Ground3D.A) * Ground3D.PX))
		_shown.append(true)
		mm.set_instance_transform(i, _at[i])
		mm.set_instance_custom_data(i, Color(h[3], lerpf(ROUND.x, ROUND.y, h[4]), lerpf(REACH.x, REACH.y, h[5]), h[6]))
	for i: int in spots.size():
		_look(i)


## Something may have been put on a spot, or taken from it: one of them is looked at each frame. `flat`: whose warnings show through.
func follow(flat: Flat3D = null) -> void:
	if flat != null:
		var m: ShaderMaterial = shape().surface_get_material(0) as ShaderMaterial
		m.set_shader_parameter(&"signs", flat.signs.get_texture())
		m.set_shader_parameter(&"flat_at", flat.corner)
		m.set_shader_parameter(&"flat_size", Vector2(flat.size))
	if spots.is_empty():
		return
	_next = (_next + 1) % spots.size()
	_look(_next)


func shown(i: int) -> bool:
	return _shown[i]


func _look(i: int) -> void:
	var free: bool = dry(_world.data, spots[i]) and not _world.decor.sprites.has(spots[i])
	if free != _shown[i]:
		_shown[i] = free
		multimesh.set_instance_transform(i, _at[i] if free else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -100, 0)))


## Bare floor, with nothing on it.
static func dry(d: WorldData, c: Vector2i) -> bool:
	return d.in_bounds(c) and not Walls.is_wall(d, c) and not Walls.is_face(d, c) and d.get_value(WorldData.Layer.PLACEABLE, c) == 0 \
		and not Purify.is_corrupted(d, c)


## The tiles of `d` that water falls on, but for those in `room`: in each square the first bare one of a few.
static func spots_of(d: WorldData, room: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not EVERY.has(d.map_id):
		return out
	var every: int = EVERY[d.map_id]
	for y: int in range(0, d.size.y, every):
		for x: int in range(0, d.size.x, every):
			var h: PackedFloat32Array = _chances(Vector2i(x, y), d.map_id + 7)
			for i: int in TRIES:
				var c: Vector2i = Vector2i(x, y) + Vector2i(int(h[i] * every), int(h[i + 1] * every))
				if dry(d, c) and not room.has_point(c):
					out.append(c)
					break
	return out


static func _chances(c: Vector2i, salt: int) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(c.x, c.y, salt))
	var out: PackedFloat32Array = []
	for i: int in 7:
		out.append(rng.randf())
	return out


## The damp spot's square on the floor, then the drop and the splashes, whose corners the shader puts where they are (UV: the corner, UV2.x: the part).
static func shape() -> ArrayMesh:
	if _shape != null:
		return _shape
	var pos: PackedVector3Array = []
	var uv: PackedVector2Array = []
	var uv2: PackedVector2Array = []
	var far: float = REACH.y * 1.3 * Ground3D.PX
	for part: int in 2 + SPLASHES:
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)] as Array[Vector2]:
			pos.append(Vector3(k.x * far, 0.0, k.y * far) if part == 0 else Vector3.ZERO)
			uv.append(k * 0.5)
			uv2.append(Vector2(part, 0.0))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	_shape = ArrayMesh.new()
	_shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_shape.custom_aabb = AABB(Vector3(-0.7, -0.1, -0.7), Vector3(1.4, 6.0, 1.4))
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = View3D.shader("res://view3d/drip.gdshader")
	_shape.surface_set_material(0, m)
	return _shape
