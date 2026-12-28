class_name DeepFeet
extends MultiMeshInstance3D
## The dark under everybody's feet on a wide dungeon's floor (Deep3D).

const MOST: int = 48
const SIZE: Vector2 = Vector2(1.1, 0.62)  ## IMPL: a figure's (units)
const BOSS: Vector2 = Vector2(2.2, 1.0)
const UP: float = 0.03
const EACH: float = 0.001  ## one over the other


func _init() -> void:
	name = &"DeepFeet"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = sheet
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	material_override = DeepLook.material("foot")


## `feet`: where they stand (units); `size`: of each spot.
func show_all(feet: Array[Vector3], size: Array[Vector2]) -> void:
	var n: int = mini(feet.size(), MOST)
	multimesh.visible_instance_count = n
	for i: int in n:
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size[i].x, 1.0, size[i].y)), Vector3(feet[i].x, UP + i * EACH, feet[i].z)))
