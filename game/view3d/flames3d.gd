class_name Flames3D
extends MultiMeshInstance3D
## View only, through a camera of whole dots (MapCam.dotted): the fire on every torch that stands or hangs as a solid, and a torch thrown (TorchThrow), four times
## as fine as the flat game's pictures of them, which Cards3D leaves out there. All in one draw, by the shader of what flies (Stuck3D): ShotArt's "fire", a flame's
## pictures and then those of the burning stick. The solid is the flat game's, and so is the light.

const MOST: int = 256  ## at once; any more are not drawn. PROVISIONAL (a base full of torches: 140 in the world, 40 in the picture)
const COLUMNS: int = 16
const CELL: float = 64.0 / MapCam.DOTS_PX  ## px
const FRAMES: int = 8
const THROWN: int = 8  ## the stick's first; as many turns of it as TorchThrow has
const FOOT: float = 20.0 / MapCam.DOTS_PX  ## px: so far under its cell's middle a flame stands
const FRAME_MS: int = 95  ## PROVISIONAL (by eye)
## Where in the flat game's picture of a flame (8x12) this one stands: px from its corner.
const WICK: Vector2 = Vector2(4.0, 11.0)

static var _look: ShaderMaterial

## What is drawn now (tests read it): where in the world, and the shader's INSTANCE_CUSTOM: the cell, the crystal whose hue it has (1: the first of
## CrystalLight.COLOURS; 0: its own).
var burning: Array[Transform3D] = []
var looks: Array[Color] = []


func _init() -> void:
	name = &"Flames3D"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = View3D.shader("res://view3d/fine_fire.gdshader")
		_look.set_shader_parameter(&"fine", ShotArt.sheet("fire"))
		_look.set_shader_parameter(&"reach", CELL / 2.0 * Ground3D.PX)
		var hues: PackedVector3Array = []
		var cores: PackedVector3Array = []
		for item: StringName in CrystalLight.COLOURS:
			var h: Color = CrystalLight.hue(item)
			var c: Color = CrystalLight.core(item)
			hues.append(Vector3(h.r, h.g, h.b))
			cores.append(Vector3(c.r, c.g, c.b))
		_look.set_shader_parameter(&"hues", hues)
		_look.set_shader_parameter(&"cores", cores)
	multimesh = Stuck3D.many(MOST, _look, CELL)
	(multimesh.mesh as QuadMesh).subdivide_depth = 1  # as what flies


## Whether a torch's fire is drawn here, not on its card.
static func draws() -> bool:
	return MapCam.now.dotted


func follow(cards: Cards3D) -> void:
	burning.clear()
	looks.clear()
	if draws():
		var t: int = Time.get_ticks_msec() / FRAME_MS
		for c: Cards3D.Card in cards.fires():
			if burning.size() >= MOST:
				break
			if c.flame != null:
				var phase: int = c.flame.get_meta(&"phase", 0)
				var up: Vector3 = Vector3(0.0, FOOT / cos(MapCam.now.angle) * Ground3D.PX, 0.0)  # a picture dot for dot is not foreshortened
				_burns(cards.spot(c, c.flame.position + c.flame.offset + WICK) + up, (t + phase * 3) % FRAMES, _hue(c.node))
			else:
				var turned: int = c.node.get_meta(TorchThrow.TURNED)
				_burns(cards.spot(c, (c.node.get_node(^"Sprite") as Sprite2D).position), THROWN + posmod(turned, TorchThrow.TURNS), 0)
	visible = not burning.is_empty()
	for i: int in burning.size():
		multimesh.set_instance_transform(i, burning[i])
		multimesh.set_instance_custom_data(i, looks[i])
	multimesh.visible_instance_count = burning.size()


func _burns(at: Vector3, cell: int, hue: int) -> void:
	burning.append(Transform3D(Stuck3D.faces(1.0 / MapCam.now.rise, 0.0), at))
	looks.append(Color(cell, hue, 0.0, 0.0))


static func _hue(lamp: Node2D) -> int:
	var item: StringName = lamp.get_meta(CrystalLight.GLASS, &"")
	return CrystalLight.COLOURS.keys().find(item) + 1
