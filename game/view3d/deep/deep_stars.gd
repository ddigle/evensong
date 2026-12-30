class_name DeepStars
extends MultiMeshInstance3D
## The ore the earth dust shows (DustView.sensed) in a wide dungeon: a star on each and the corners of its tile. The flat game's own stars lie on the
## floor, and here the rock stands over it. They stay at that height and are seen through the rock: on top of it the five tiles behind a floor's southern
## edge would be one line, for the rock rises there just as the camera looks down.

const MOST: int = 256
const OUT_TICKS: float = 45.0  ## PROVISIONAL (by eye): how long they go out for

var cells: Array[Vector2i] = []


func _init() -> void:
	name = &"DeepStars"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _shape()
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	var look: ShaderMaterial = DeepLook.material("sense")
	look.render_priority = 3  # over the warnings' (DeepWarn)
	material_override = look


## The map's size (units): they are anywhere on it.
func setup(size: Vector2) -> void:
	custom_aabb = AABB(Vector3(0, -1, 0), Vector3(size.x, 6, size.y))


## What `dust` shows on the map of `data` now (null: nothing).
func follow(dust: DustView, data: WorldData) -> void:
	var now: Array[Vector2i] = []
	if dust != null and dust.sense_left > 0:
		now.assign(dust.sensed.filter(func(c: Vector2i) -> bool: return Walls.ore_at(data, c) != Walls.ORE_NONE))  # not what is mined meanwhile
		(material_override as ShaderMaterial).set_shader_parameter(&"left", minf(dust.sense_left / OUT_TICKS, 1.0))
	visible = not now.is_empty()
	if now == cells:
		return
	cells = now
	multimesh.visible_instance_count = mini(cells.size(), MOST)
	for i: int in multimesh.visible_instance_count:
		var c: Vector2i = cells[i]
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(c.x + 0.5, 0.0, c.y + 0.5)))
		multimesh.set_instance_color(i, DustView.ORE_COLORS[Walls.ore_at(data, c)].srgb_to_linear())
		multimesh.set_instance_custom_data(i, Color(DeepPlan.hash01(c.x, c.y), 0.0, 0.0))


## A tile on the ground (its corners), and over it the star's square, which the shader turns to the camera.
static func _shape() -> ArrayMesh:
	var bag: SurfaceTool = SurfaceTool.new()
	bag.begin(Mesh.PRIMITIVE_TRIANGLES)
	for star: float in [0.0, 1.0] as Array[float]:
		for uv: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)] as Array[Vector2]:
			bag.set_uv(uv)
			bag.set_uv2(Vector2(star, 0.0))
			bag.add_vertex(Vector3(uv.x - 0.5, 0.0, uv.y - 0.5))
	return bag.commit()
