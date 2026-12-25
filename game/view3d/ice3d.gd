class_name Ice3D
extends Node3D
## View only: the frozen tiles of the village's water (R89, DustView) as plates over it. The water lies under the ground's level here and its bed deeper, so
## the plates of the flat game would lie on the bed; whoever walks on one stands on it (Ground3D.frozen).

## The plates' top (units; the water's is View3D.POND_Y). PROVISIONAL (by eye).
const TOP: float = -0.09

var ground: Ground3D
var dust: DustView
var plates: Dictionary[Vector2i, MeshInstance3D] = {}
var _rev: int = -1
var _one: PlaneMesh


func setup(p_ground: Ground3D, p_dust: DustView) -> void:
	ground = p_ground
	dust = p_dust
	var side: float = Config.TILE + 2.0 * DustView.BANK_PX
	_one = PlaneMesh.new()
	_one.size = Vector2(side, side / Ground3D.A) * Ground3D.PX


func follow() -> void:
	if dust.revision == _rev:
		return
	_rev = dust.revision
	for c: Vector2i in plates.keys():
		if not dust.is_ice(c):
			plates[c].queue_free()
			plates.erase(c)
			ground.frozen.erase(c)
	for c: Vector2i in dust.plates:
		if plates.has(c) or not dust.is_ice(c):
			continue
		var p: MeshInstance3D = MeshInstance3D.new()
		p.mesh = _one
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load("res://view3d/ice.gdshader") as Shader
		m.set_shader_parameter(&"plate", dust.plates[c].texture)
		p.material_override = m
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var at: Vector2 = (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE
		p.position = Vector3(at.x * Ground3D.PX, TOP, at.y / Ground3D.A * Ground3D.PX)
		add_child(p)
		plates[c] = p
		ground.frozen[c] = TOP
	for c: Vector2i in plates:
		var open: Array[float] = []
		for n: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT] as Array[Vector2i]:
			open.append(1.0 if dust.data.get_value(WorldData.Layer.PLACEABLE, c + n) == WorldData.PLACEABLE_VILLAGE_WATER else 0.0)
		(plates[c].material_override as ShaderMaterial).set_shader_parameter(&"open", Vector4(open[0], open[1], open[2], open[3]))
