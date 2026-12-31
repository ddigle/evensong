class_name DeepStars
extends MultiMeshInstance3D
## The ore the earth dust shows (DustView.sensed) in a wide dungeon: a star on each and the corners of its tile. The flat game's own stars lie on the
## floor, and here the rock stands over it. They stay at that height and are seen through the rock: on top of it those of the tiles behind a floor's
## southern edge would lie on one another, for the rock rises there about as steeply as the camera looks down.

const MOST: int = 256
const OUT_TICKS: float = 45.0  ## PROVISIONAL (by eye): how long they go out for

var cells: Dictionary[Vector2i, Color] = {}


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
	look.render_priority = 4  # over the warnings' (DeepWarn)
	material_override = look


## The map's size (units): they are anywhere on it.
func setup(size: Vector2) -> void:
	custom_aabb = AABB(Vector3(0, -1, 0), Vector3(size.x, 6, size.y))


## What `dust` shows on the map of `data` now (null: nothing).
func follow(dust: DustView, data: WorldData) -> void:
	var now: Dictionary[Vector2i, Color] = {}
	if dust != null and (dust.sense_left > 0 or not dust.marked.is_empty()):
		now = shown(dust, data)
		(material_override as ShaderMaterial).set_shader_parameter(&"left", minf(dust.sense_left / OUT_TICKS, 1.0) if dust.marked.is_empty() else 1.0)
	visible = not now.is_empty()
	if now == cells:
		return
	cells = now
	multimesh.visible_instance_count = mini(cells.size(), MOST)
	var at: Array[Vector2i] = cells.keys()
	for i: int in multimesh.visible_instance_count:
		var c: Vector2i = at[i]
		var elite: bool = dust.marked.has(c)
		var one: bool = elite or dust.buried.has(c)  # what lies buried glows as one, a crystal with longer rays, and so an elite
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(c.x + 0.5, 0.0, c.y + 0.5)))
		multimesh.set_instance_color(i, cells[c].srgb_to_linear())
		multimesh.set_instance_custom_data(i, Color(0.0 if one else DeepPlan.hash01(c.x, c.y), float(one), float(elite or one and Element.CRYSTALS.has(dust.buried[c])), 0.0))


## The tiles with a star and its colour, as in the flat game (DustView): the ore and what lies buried, but not what is dug meanwhile; the elites he is shown.
static func shown(dust: DustView, data: WorldData) -> Dictionary[Vector2i, Color]:
	var out: Dictionary[Vector2i, Color] = {}
	for c: Vector2i in dust.sensed:
		var ore: int = Walls.ore_at(data, c)
		if ore != Walls.ORE_NONE:
			out[c] = DustView.ORE_COLORS[ore]
	for c: Vector2i in dust.buried:
		if Walls.is_wall(data, c):
			out[c] = dust.buried_colour(c)
	for c: Vector2i in dust.marked:
		out[c] = DustView.MARK
	return out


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
