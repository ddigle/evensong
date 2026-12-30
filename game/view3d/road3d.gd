class_name Road3D
extends Node3D
## View only: a row of small golden glints climbs where a lamp of the pilgrims' road is wanted (Main.road_wanted): not the steady beam over what a
## falling star left.

## PROVISIONAL (by eye): its height (units) and colour.
const HIGH: float = 3.5
const HUE: Color = Color(1.0, 0.74, 0.34)
## PROVISIONAL (by eye): the halo about a village lamp lit by hand: how wide (units) and how strong, and from which darkness on it gives way to the night's look.
const HALO_WIDE: float = 2.0
const HALO: float = 0.6
const HALO_TILL: float = 0.7

var _ground: Ground3D
var _beams: Array[MeshInstance3D] = []
var _halos: Array[Sprite3D] = []
var strong: float = HALO  # another in tools/desk-check/lamp_evening


func setup(ground: Ground3D) -> void:
	name = &"Road3D"
	_ground = ground


func follow(spots: Array[Vector2i]) -> void:
	while _beams.size() < spots.size():
		var b: MeshInstance3D = Star3D.strip(2.0)
		add_child(b)
		_beams.append(b)
	for i: int in _beams.size():
		_beams[i].visible = i < spots.size()
		if _beams[i].visible:
			var m: ShaderMaterial = _beams[i].material_override
			m.set_shader_parameter(&"head", _ground.at(Vector2(spots[i] * Config.TILE) + Vector2(8.0, 10.0)))
			m.set_shader_parameter(&"back", Vector3(0.0, HIGH, 0.0))
			m.set_shader_parameter(&"hue", HUE)


## The halo about lamp `i` at `at` (units), `much` of it (0..1).
func halo(i: int, at: Vector3, much: float) -> void:
	while _halos.size() <= i:
		var s: Sprite3D = Sprite3D.new()
		s.texture = TorchLight.soft_texture_for(32)
		s.pixel_size = HALO_WIDE / s.texture.get_width()
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(s)
		_halos.append(s)
	_halos[i].visible = much > 0.0
	_halos[i].position = at
	_halos[i].modulate = Color(HUE, strong * much)
