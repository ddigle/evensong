class_name Raise3D
extends Node3D
## View only, through a camera whose picture is of whole dots (MapCam.dotted): the moment the altar goes up a tier (AltarRaise, whose ages and distances these are).
## The flat game's ring of squares was five dots thick there and its flare a picture of blocks. Here a thin line of light runs over the ground to the new light's
## edge, with glints where it has passed, and a shaft of light stands on the altar: whole at the last tier, slimmer before (the flat game has none there: its
## picture was cut to the last altar). Nothing of it is a picture: raise_ring.gdshader and raise_light.gdshader draw it dot by dot.

const TOP: float = 0.95  ## how high the altar's top is (units): the shaft stands on it
const SIZE: Vector2 = Vector2(6.0, 9.0)  ## the card it is drawn on (units), with its foot
const FOOT: float = 1.0  ## of it so much is under the altar's top
const PAST: float = 6.0  ## px of ground beyond the new light's edge
const SLIM: float = 0.55  ## PROVISIONAL (by eye): how wide the shaft is before the last tier
## PROVISIONAL (by eye): the light it casts, how far (units), and its motes.
const LIGHT: float = 7.0
const RANGE: float = 9.0
const MOTES: int = 60
const SPREAD: Vector2 = Vector2(84.0, 64.0)  ## px: where they rise

var ring: MeshInstance3D
var shaft: MeshInstance3D
var light: OmniLight3D
var _of: AltarRaise
var _rises: bool = false  # it has begun
var _ground: Ground3D
var _rite: Rite3D
var _ring_look: ShaderMaterial
var _shaft_look: ShaderMaterial


func setup(ground: Ground3D, rite: Rite3D) -> void:
	name = &"Raise3D"
	_ground = ground
	_rite = rite
	_ring_look = ShaderMaterial.new()
	_ring_look.shader = View3D.shader("res://view3d/raise_ring.gdshader")
	_shaft_look = ShaderMaterial.new()
	_shaft_look.shader = View3D.shader("res://view3d/raise_light.gdshader")
	_shaft_look.render_priority = 22  # over the flames and glows of the altar it stands on


## `v`: the raise that runs on the map shown (null: none).
func follow(v: AltarRaise, flat: Flat3D) -> void:
	if v == null or not MapCam.now.dotted:
		_clear()
		return
	if v != _of:
		_clear()
		_begin(v)  # while it waits for the camera, if it does: its cloth takes longer than a frame has
	if v.age < 0:
		return
	if not _rises:
		_rises = true
		if _rite != null:
			_rite.motes(Rect2(v.position - SPREAD / 2.0, SPREAD), roundi(MOTES * (1.0 if v.whole else SLIM)), Rite3D.HUE)
	ring.visible = v.age < Config.ALTAR_RAISE_RING_TICKS
	_ring_look.set_shader_parameter(&"reach", v.reach(v.age))
	_ring_look.set_shader_parameter(&"there", minf((1.0 - float(v.age) / Config.ALTAR_RAISE_RING_TICKS) * 3.0, 1.0))
	flat.tell_signs([_ring_look] as Array[ShaderMaterial])
	var t: float = float(v.age) / Config.ALTAR_RAISE_FLARE_TICKS
	shaft.visible = t < 1.0
	light.visible = t < 1.0
	_shaft_look.set_shader_parameter(&"gone", t)
	light.light_energy = LIGHT * opened(t) * (1.0 if v.whole else SLIM)


## How far open the shaft is when `t` of it has gone (0 .. 1): at once, and then it closes slowly. raise_light.gdshader has the same.
static func opened(t: float) -> float:
	return smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.3, 1.0, t))


func _begin(v: AltarRaise) -> void:
	_of = v
	var half: float = v.radius + PAST
	ring = BurningGround3D.cloth(_ground, v.position, half, _ring_look)
	_ring_look.set_shader_parameter(&"half_", half)
	add_child(ring)
	shaft = MeshInstance3D.new()
	var card: QuadMesh = QuadMesh.new()
	card.size = SIZE
	card.center_offset = Vector3(0.0, SIZE.y / 2.0 - FOOT, 0.0)
	shaft.mesh = card
	shaft.material_override = _shaft_look
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.extra_cull_margin = SIZE.y
	shaft.position = _ground.rest(v.position) + Vector3(0.0, TOP, 0.0)
	_shaft_look.set_shader_parameter(&"much", 1.0 if v.whole else SLIM)
	add_child(shaft)
	light = OmniLight3D.new()
	light.light_color = Rite3D.HUE
	light.omni_range = RANGE
	light.position = Vector3(0.0, 1.6, 0.0)
	light.add_to_group(View3D.DEEDS)
	shaft.add_child(light)
	ring.visible = false
	shaft.visible = false
	light.visible = false  # by itself too: it is counted among the deeds' lights (View3D.falls)


func _clear() -> void:
	_of = null
	_rises = false
	if ring != null:
		ring.queue_free()
		shaft.queue_free()
	ring = null
	shaft = null
	light = null
