class_name Flames3D
extends MultiMeshInstance3D
## View only, through a camera of whole dots (MapCam.dotted): the fire of every solid that has one (Cards3D.FIRES), and a torch thrown (TorchThrow), four times
## as fine as the flat game's pictures of them, which Cards3D leaves out there; and the candles of no solid (`candles`: the rare zone's stones). All in one draw, by the shader of what flies (Stuck3D): ShotArt's "fire", eight
## pictures of each. The solid is the flat game's, and so is the light.

const MOST: int = 256  ## at once; any more are not drawn. PROVISIONAL (a base full of torches: 140 in the world, 40 in the picture)
const COLUMNS: int = 16
const CELL: float = 64.0 / MapCam.DOTS_PX  ## px
const FRAMES: int = 8
enum {TORCH = 0, THROWN = 8, HERESY = 16, HERESY_SMALL = 24, HEARTH = 32, CANDLE = 40}  ## the first of each; of the stick thrown as many turns as TorchThrow has
const FOOT: float = 20.0 / MapCam.DOTS_PX  ## px: so far under its cell's middle a flame stands
const FRAME_MS: int = 95  ## PROVISIONAL (by eye)

static var _look: ShaderMaterial

## What is drawn now (tests read it): where in the world, and the shader's INSTANCE_CUSTOM: the cell, the crystal whose hue it has (1: the first of
## CrystalLight.COLOURS; 0: its own), and a candle's middle over its foot (dots).
var burning: Array[Transform3D] = []
var looks: Array[Color] = []
## Those others (View3D): where in the world the foot of what each is on is, and how far over that its wick ends (px, to the right and up).
var candles: PackedVector3Array = []
var wicks: PackedVector2Array = []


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


## Whether the fires are drawn here, not on the cards.
static func draws() -> bool:
	return MapCam.now.dotted


func follow(cards: Cards3D) -> void:
	burning.clear()
	looks.clear()
	if draws():
		var t: int = Time.get_ticks_msec() / FRAME_MS
		var up: Vector3 = Vector3(0.0, FOOT / cos(MapCam.now.angle) * Ground3D.PX, 0.0)  # a picture dot for dot is not foreshortened
		for c: Cards3D.Card in cards.fires():
			if burning.size() + maxi(c.wicks.size(), 1) > MOST:
				break
			if c.thrown:
				var turned: int = c.node.get_meta(TorchThrow.TURNED)
				_burns(cards.spot(c, (c.node.get_node(^"Sprite") as Sprite2D).position), THROWN + posmod(turned, TorchThrow.TURNS), 0)
				continue
			for i: int in c.wicks.size():
				var flame: Sprite2D = c.flames[i] if is_instance_valid(c.flames[i]) else null
				if flame != null and flame.visible:
					var phase: int = flame.get_meta(&"phase", 0)
					_burns(c.wicks[i] + up, c.burns[i] + (t + phase * 3) % FRAMES, _hue(c.node))
		for i: int in mini(candles.size(), MOST - burning.size()):
			var over: Vector2 = wicks[i] + Vector2(0.0, FOOT)
			_burns(candles[i] + MapCam.now.turned(Vector3.RIGHT) * over.x * Ground3D.PX + up * (over.y / FOOT), CANDLE + (t + i * 3) % FRAMES, 0, over * MapCam.DOTS_PX)
	visible = not burning.is_empty()
	for i: int in burning.size():
		multimesh.set_instance_transform(i, burning[i])
		multimesh.set_instance_custom_data(i, looks[i])
	multimesh.visible_instance_count = burning.size()


func _burns(at: Vector3, cell: int, hue: int, over: Vector2 = Vector2.ZERO) -> void:
	burning.append(Transform3D(Stuck3D.faces(1.0 / MapCam.now.rise, 0.0), at))
	looks.append(Color(cell, hue, over.x, over.y))


static func _hue(lamp: Node2D) -> int:
	var item: StringName = lamp.get_meta(CrystalLight.GLASS, &"")
	return CrystalLight.COLOURS.keys().find(item) + 1
