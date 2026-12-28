class_name Road3D
extends Node3D
## View only: a pale beam stands where a lamp of the pilgrims' road is wanted (Main.road_wanted), as over what a falling star left.

## PROVISIONAL (by eye): its height (units) and colour.
const HIGH: float = 5.0
const HUE: Color = Color(1.0, 0.82, 0.5)

var _ground: Ground3D
var _beams: Array[MeshInstance3D] = []


func setup(ground: Ground3D) -> void:
	name = &"Road3D"
	_ground = ground


func follow(spots: Array[Vector2i]) -> void:
	while _beams.size() < spots.size():
		var b: MeshInstance3D = Star3D.strip(1.0)
		add_child(b)
		_beams.append(b)
	for i: int in _beams.size():
		_beams[i].visible = i < spots.size()
		if _beams[i].visible:
			var m: ShaderMaterial = _beams[i].material_override
			m.set_shader_parameter(&"head", _ground.at(Vector2(spots[i] * Config.TILE) + Vector2(8.0, 10.0)))
			m.set_shader_parameter(&"back", Vector3(0.0, HIGH, 0.0))
			m.set_shader_parameter(&"hue", HUE)
