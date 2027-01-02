class_name Ward3D
extends Node3D
## View only: from the chest of everybody who keeps a shrine (ShrineWatch) a tie to its top (ward.gdshader), as ShrineWard's glow on it: who stands before them
## hides them.

## Where it ends: his chest (px over his feet; PROVISIONAL, by eye), the skull on a small shrine's solid (px over its foot, and units behind its front) and the
## same of the altar in the first dungeon, whose two solids are 33 and 53 px high.
const CHEST_PX: float = 11.0
const TOP_PX: float = 19.0
const TOP_BACK: float = 0.75
const ALTAR_TOP_PX: float = 29.0
const ALTAR_TOP_BACK: float = 0.5
## PROVISIONAL (by eye): how high the two are (px) over the middle of what they stand on where the picture is of whole dots, and the ground turned.
const TOP_MA: float = 16.0
const ALTAR_TOP_MA: float = 30.0
## PROVISIONAL (by eye): how far it hangs through there, of its length and at most (units), and how many straight pieces it is of.
const SAG: float = 0.1
const SAG_MOST: float = 0.4
const PIECES: int = 16
## PROVISIONAL (by eye): how much of its colours there is in a picture of whole dots, out on the grass and below ground.
const DIM_OUT: float = 0.8
const DIM_BELOW: float = 0.6

var _ground: Ground3D
var _ties: Array[MeshInstance3D] = []


func setup(ground: Ground3D) -> void:
	name = &"Ward3D"
	_ground = ground


## One frame of arena `a` (null: none is shown).
func follow(a: Arena) -> void:
	var n: int = 0
	for h: HereticSim in (a.heretics if a != null else [] as Array[HereticSim]):
		var at: Rect2i = ShrineWatch.kept_by(a, h) if h.keeper else Rect2i()
		if not at.has_area():
			continue
		if n == _ties.size():
			_ties.append(_tie())
		var small: bool = at.size == Vector2i.ONE
		var top: Vector3 = _ground.at(ShrineWatch.middle(at), TOP_MA if small else ALTAR_TOP_MA) if MapCam.now.dotted \
			else _ground.at(Vector2(ShrineWatch.middle(at).x, at.end.y * Config.TILE), (TOP_PX if small else ALTAR_TOP_PX) / MapCam.now.rise) \
				+ Vector3(0.0, 0.0, -TOP_BACK if small else -ALTAR_TOP_BACK)
		var m: ShaderMaterial = _ties[n].material_override
		m.set_shader_parameter(&"head", top)
		m.set_shader_parameter(&"dim", DIM_OUT if a.data.map_id == Config.MAP_SURFACE else DIM_BELOW)
		var back: Vector3 = _ground.at(h.pos, CHEST_PX / MapCam.now.rise) - top
		m.set_shader_parameter(&"back", back)
		m.set_shader_parameter(&"sag", minf(back.length() * SAG, SAG_MOST) if MapCam.now.dotted else 0.0)
		_ties[n].visible = true
		n += 1
	for i: int in range(n, _ties.size()):
		_ties[i].visible = false


## How many are to be seen (tests).
func shown() -> int:
	return _ties.filter(func(t: MeshInstance3D) -> bool: return t.visible).size()


func _tie() -> MeshInstance3D:
	var t: MeshInstance3D = Star3D.strip(0.0, PIECES)
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = View3D.shader("res://view3d/ward.gdshader")
	t.material_override = m
	add_child(t)
	return t
