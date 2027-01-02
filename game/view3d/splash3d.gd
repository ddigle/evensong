class_name Splash3D
extends MultiMeshInstance3D
## View only, through a camera of whole dots (MapCam.dotted): the thrown potions that broke (Arena.Splash), four times as fine as the flat game's picture of
## one, which CombatView leaves out there. It stands on the ground in the world: what is nearer than its middle is before it, and its ring lies round the feet.
## All in one draw, by the shader of what flies (Stuck3D): ShotArt's "smash", a row for each Potions.Effect. Burst3D is the same of other pictures.

const SPILLS: Array[String] = ["sack"]  ## sheets whose green is liquid: it lies on the ground, under every warning there, whoever burst and on whosever screen
const MOST: int = 16  ## at once; any more are not drawn. PROVISIONAL (nine players throw no more in so short a time). Burst3D has more
const COLUMNS: int = 8  ## the pictures of one
const CELL: float = 224.0 / MapCam.DOTS_PX  ## px
const FOOT: float = 24.0 / MapCam.DOTS_PX  ## px: so far under its cell's middle the ground it broke on is
const SPARE: float = 1.1  ## IMPL: what is drawn on is so much larger than the cell: far off a dot is a little more than one of the picture's, and the drops went over its edge

## By the picture it is of.
static var _looks: Dictionary[String, ShaderMaterial] = {}

## What is drawn now (tests read it): where in the world, how high the ground is there (units), and the cell.
var broken: Array[Transform3D] = []
var lies: PackedFloat32Array = []
var cells: PackedInt32Array = []
## Whether it is seen the other way round.
var turned: Array[bool] = []
var most: int
var _foot: float


## `sheet` of ShotArt, its cell and its foot (as CELL and FOOT), and the shader it is drawn by (fine_*.gdshader).
func _init(sheet: String = "smash", cell: float = CELL, foot: float = FOOT, p_most: int = MOST, drawn: String = "splash") -> void:
	most = p_most
	name = &"Splash3D"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	_foot = foot
	if not _looks.has(sheet):
		var look: ShaderMaterial = ShaderMaterial.new()
		look.shader = View3D.shader("res://view3d/fine_%s.gdshader" % drawn)
		look.set_shader_parameter(&"fine", ShotArt.sheet(sheet))
		look.set_shader_parameter(&"reach", cell * SPARE / 2.0 * Ground3D.PX)
		_looks[sheet] = look
		if SPILLS.has(sheet):
			look.set_shader_parameter(&"spills", 1.0)
			var spilt: ShaderMaterial = ShaderMaterial.new()
			spilt.shader = View3D.shader("res://view3d/fine_spilt.gdshader")
			for k: StringName in [&"fine", &"reach"] as Array[StringName]:
				spilt.set_shader_parameter(k, look.get_shader_parameter(k))
			look.next_pass = spilt
	multimesh = Stuck3D.many(most, _looks[sheet], cell * SPARE)
	(multimesh.mesh as QuadMesh).subdivide_depth = 1  # as what flies


## Whether what breaks is drawn here, not on the upper picture.
static func draws() -> bool:
	return MapCam.now.dotted


func follow(arena: Arena, ground: Ground3D) -> void:
	broken.clear()
	lies.clear()
	cells.clear()
	turned.clear()
	if draws() and arena != null:
		_look_for(arena, ground)
	visible = not broken.is_empty()
	for i: int in broken.size():
		multimesh.set_instance_transform(i, broken[i])
		multimesh.set_instance_custom_data(i, Color(cells[i], lies[i], float(turned[i]), 0.0))
	multimesh.visible_instance_count = broken.size()


## What there is to draw of it.
func _look_for(arena: Arena, ground: Ground3D) -> void:
	for s: Arena.Splash in arena.splashes:
		_breaks(s.pos, cell_of(Potions.effect_of(s.item), s.age), ground)
	for z: Arena.Zone in arena.zones:
		if z.kind == Arena.ZoneKind.MIST and not Sent.flies(z) and z.age - Sent.TICKS < Config.SPLASH_SHOW_TICKS:
			_breaks(z.pos, cell_of(Potions.Effect.HEAL, z.age - Sent.TICKS), ground)


## `high`: so many px over the ground.
func _breaks(at: Vector2, cell: int, ground: Ground3D, other_way: bool = false, high: float = 0.0) -> void:
	if broken.size() < most:
		var up: Vector3 = Vector3(0.0, _foot / cos(MapCam.now.angle) * Ground3D.PX, 0.0)  # a picture dot for dot is not foreshortened
		broken.append(Transform3D(Stuck3D.faces(1.0 / cos(MapCam.now.angle), 0.0), ground.at(at, high / MapCam.now.rise) + up))
		lies.append(ground.height(at))
		cells.append(cell)
		turned.append(other_way)


## The picture of a potion with effect `effect` that broke `age` ticks ago.
static func cell_of(effect: int, age: int) -> int:
	return maxi(effect, 0) * COLUMNS + clampi(age * COLUMNS / maxi(Config.SPLASH_SHOW_TICKS, 1), 0, COLUMNS - 1)
