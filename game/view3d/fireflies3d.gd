class_name Fireflies3D
extends Node3D
## View only: the fireflies that lead him (FireflyNight): a swarm that wanders about its place with a little light under it, a string of them on the way to the
## next, a ring over the mushrooms as these come up, and off into the night. Where each of them is follows from the night and the clock alone.

## PROVISIONAL (by eye), all of these: how many; how wide they wander about their place and how high over the ground (least, most; px); how far the string
## swings to the side and how much higher they fly on the way (px); how fast the ring goes round (radians a
## second) and how high it is over the ground (px); their colour and their light's, how far it reaches and how strong it is.
const MOST: int = 40
const WIDE: float = 22.0
const HIGH: Vector2 = Vector2(5.0, 26.0)
const SWING: float = 14.0
const ARCH: float = 12.0
const ROUND: float = 1.1
const RING_HIGH: float = 11.0
const HUE: Color = Color(2.6, 2.1, 0.8)
const LIGHT: Color = Color(0.86, 0.95, 0.46)
const REACH: float = 6.5
const ENERGY: float = 2.2
## The soft sound of each mushroom goes up this scale (semitones).
const STEPS: PackedInt32Array = [-9, -7, -5, -2, 0, 3, 5, 7]

var _ground: Ground3D
var _flies: MultiMeshInstance3D
var _lamp: OmniLight3D
var _rang: int = -1  # how many mushrooms were heard, less one


func _init() -> void:
	name = &"Fireflies3D"
	visible = false


func setup(ground: Ground3D) -> void:
	_ground = ground
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 0.05
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = MOST
	_flies = MultiMeshInstance3D.new()
	_flies.multimesh = mm
	_flies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flies.custom_aabb = AABB(Vector3(-1000.0, -10.0, -1000.0), Vector3(3000.0, 60.0, 3000.0))
	_flies.material_override = View3D.bit_look(View3D.Bit.FLY) if MapCam.now.dotted else _plain()
	add_child(_flies)
	_lamp = OmniLight3D.new()
	_lamp.omni_range = REACH
	_lamp.light_color = LIGHT
	_lamp.shadow_enabled = false
	_lamp.add_to_group(View3D.DEEDS)
	add_child(_lamp)


static func _plain() -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return m


## One frame of `night` at tick `ticks` of its day.
func follow(night: FireflyNight, ticks: int) -> void:
	visible = night.is_seen(ticks)
	_lamp.visible = visible  # itself: what it gives to who stands there is asked of it (View3D.falls)
	if not visible:
		_rang = -1
		return
	var there: float = much(night, ticks)
	var midst: Vector2 = Vector2.ZERO
	for i: int in MOST:
		var at: Vector3 = place(night, ticks, i)
		midst += Vector2(at.x, at.y) / MOST
		_flies.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, _ground.at(Vector2(at.x, at.y), at.z)))
		_flies.multimesh.set_instance_color(i, Color(HUE, there))
	_lamp.position = _ground.at(midst, 14.0)
	_lamp.light_energy = ENERGY * there
	var nth: int = rung(night, ticks)
	if nth > _rang:
		Sfx.play(&"lamp_lit", night.middle(night.leg) + Vector2(WildGrowth.RING[nth]) * Config.TILE, STEPS[nth])
	_rang = nth


## Which mushroom of the ring came up last (-1: none yet).
static func rung(night: FireflyNight, ticks: int) -> int:
	var on: int = ticks - night.ring_from - FireflyNight.SPIN_TICKS
	return mini(on / FireflyNight.EACH_TICKS, STEPS.size() - 1) if night.ring_from >= 0 and on >= 0 else -1


## How much of them is there (0..1).
static func much(night: FireflyNight, ticks: int) -> float:
	var out: float = 1.0
	if night.leg == 0:
		out = clampf((ticks - night.since) / float(FireflyNight.FADE_TICKS), 0.0, 1.0)
	if night.gone >= 0:
		out = minf(out, 1.0 - clampf((ticks - night.gone) / float(FireflyNight.FADE_TICKS), 0.0, 1.0))
	return out


## Where the `i`-th is: x and y on the map, z over the ground (px).
static func place(night: FireflyNight, ticks: int, i: int) -> Vector3:
	var a: float = fposmod(i * 0.61803, 1.0)
	var b: float = fposmod(i * 0.41421, 1.0)
	var t: float = ticks / float(Config.NET_TICK_RATE)
	var turn: float = (b + t * (0.07 + 0.09 * a) * (1.0 if i % 2 == 0 else -1.0)) * TAU
	var off: Vector2 = Vector2.from_angle(turn) * WIDE * sqrt(a) * (0.8 + 0.2 * sin(t * 0.9 + b * TAU))
	var high: float = lerpf(HIGH.x, HIGH.y, b) + 3.0 * sin(t * 1.7 + a * TAU)
	var at: Vector2 = night.middle(night.leg)
	if night.leg > 0 and ticks < night.since + night.fly_ticks() + FireflyNight.STRING_TICKS:
		var from: Vector2 = night.middle(night.leg - 1)
		var way: float = smoothstep(0.0, 1.0, (ticks - night.since - i * float(FireflyNight.STRING_TICKS) / MOST) / float(night.fly_ticks()))
		var mid: float = sin(way * PI)
		at = from.lerp(at, way) + (at - from).orthogonal().normalized() * sin(way * TAU * 1.5) * SWING * mid
		off *= 1.0 - 0.75 * mid
		high += ARCH * mid
	if night.ring_from >= 0:
		var made: float = smoothstep(0.0, 1.0, (ticks - night.ring_from) / float(FireflyNight.SPIN_TICKS))
		var goes: float = (i / float(MOST)) * TAU + (ticks - night.ring_from) / float(Config.NET_TICK_RATE) * ROUND
		off = off.lerp(Vector2.from_angle(goes) * (WildGrowth.RING[0].x * Config.TILE + 3.0 * sin(t * 2.0 + b * TAU)), made)
		high = lerpf(high, RING_HIGH + 3.0 * sin(t * 1.7 + a * TAU), made)
	if night.gone >= 0:
		var far: float = clampf((ticks - night.gone) / float(FireflyNight.FADE_TICKS), 0.0, 1.0)
		off *= 1.0 + far
		high += 40.0 * far * far * (0.5 + a)
	return Vector3(at.x + off.x, at.y + off.y, high)
