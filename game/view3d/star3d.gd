class_name Star3D
extends Node3D
## View only: a falling star (FallingStar, Main.star): it comes over the player on its way to where it lands, whatever way
## that is, with its light on the ground; it lands in a wave of light, and a pale beam stands there until what it left is taken, or till morning.

## PROVISIONAL (by eye): how high it is over the player (units), and how high for each unit it still has to go; its trail (units); its light.
const OVER: float = 7.5
const TRAIL: float = 8.0
const PAST: float = 26.0
const LIGHT: float = 7.0
const BEAM: float = 8.0
## The first of many (StarShower) sets out in the picture itself, on the side away from where it lands: how far out in it (0 its middle, 1 its edge), and in how
## many ticks it shines up there.
const SETS_OUT: float = 0.7
const SHINES_UP: int = 20
const HUES: Dictionary[StringName, Color] = {&"crystal_fire": Color(1.0, 0.6, 0.35), &"crystal_ice": Color(0.55, 0.8, 1.0), &"crystal_earth": Color(0.75, 1.0, 0.55)}

var landed: int = 0  # tests
var _ground: Ground3D
var _rite: Rite3D
var _trail: MeshInstance3D
var _beam: MeshInstance3D
var _lamp: OmniLight3D
var _from: Vector3 = Vector3.INF
var _was: int = -1


func _init() -> void:
	name = &"Star3D"


func setup(ground: Ground3D, rite: Rite3D) -> void:
	_ground = ground
	_rite = rite
	_trail = strip(0.0)
	_beam = strip(1.0)
	add_child(_trail)
	add_child(_beam)
	_lamp = OmniLight3D.new()
	_lamp.omni_range = 13.0
	_lamp.shadow_enabled = false
	_lamp.visible = false
	_lamp.add_to_group(View3D.DEEDS)
	add_child(_lamp)


static func strip(beam: float, pieces: int = 1) -> MeshInstance3D:
	var uv: PackedVector2Array = []
	for i: int in pieces:
		var a: float = float(i) / pieces
		var b: float = float(i + 1) / pieces
		uv.append_array([Vector2(a, -0.5), Vector2(b, -0.5), Vector2(b, 0.5), Vector2(a, -0.5), Vector2(b, 0.5), Vector2(a, 0.5)] as Array[Vector2])
	var pos: PackedVector3Array = []
	pos.resize(uv.size())
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_TEX_UV] = uv
	var made: ArrayMesh = ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = View3D.shader("res://view3d/star.gdshader")
	m.set_shader_parameter(&"beam", beam)
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = made
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 2e3, 2e5))  # the shader puts it
	n.visible = false
	return n


## One frame of star `star` at tick `ticks` of its day; `me`: the player's feet (world px). `view`: the picture's size (px) for one that sets out in it (ZERO:
## it comes from behind him).
func follow(data: WorldData, star: FallingStar, ticks: int, me: Vector2, view: Vector2 = Vector2.ZERO) -> void:
	var falls: bool = star.falls(ticks) and star.at.x >= 0 and ticks < star.tick
	var lies: Vector2i = Vector2i(-1, -1) if falls else star.lies(data, ticks)
	_trail.visible = falls
	_beam.visible = lies.x >= 0
	_lamp.visible = falls or lies.x >= 0
	if not falls:
		_from = Vector3.INF
	if not _lamp.visible:
		if ticks < star.tick or ticks - star.tick >= FallingStar.LATE:
			_was = ticks
		return
	var hue: Color = HUES[star.what(data)]
	var px: Vector2 = Vector2((star.at if falls else lies) * Config.TILE) + Vector2(8.0, 10.0)
	_lamp.light_color = hue
	if falls:
		var end: Vector3 = _ground.at(px, 4.0)
		if _from == Vector3.INF:
			_from = _start(end, _ground.at(me)) if view == Vector2.ZERO else within(MapCam.now, view, end, _ground.at(me))
		var at: Vector3 = _from.lerp(end, 1.0 - (star.tick - ticks) / float(FallingStar.FALL_TICKS))
		var m: ShaderMaterial = _trail.material_override
		m.set_shader_parameter(&"head", at)
		m.set_shader_parameter(&"back", (_from - end).normalized() * TRAIL)
		m.set_shader_parameter(&"hue", hue)
		var there: float = 1.0 if view == Vector2.ZERO else clampf((ticks - star.tick + FallingStar.FALL_TICKS) / float(SHINES_UP), 0.0, 1.0)
		m.set_shader_parameter(&"there", there)
		_lamp.position = at
		_lamp.light_energy = LIGHT * there
		_was = ticks
		return
	if _was >= 0 and _was < star.tick and ticks - star.tick < FallingStar.LATE:
		landed += 1
		Sfx.play(&"star_lands", px)
		_rite.wave(px, 70.0, 1.6, hue, 8.0)
		_rite.motes(Rect2(px - Vector2(30, 20), Vector2(60, 40)), 60, hue)
		_was = ticks
	elif ticks - star.tick >= FallingStar.LATE:
		_was = ticks
	var b: ShaderMaterial = _beam.material_override
	b.set_shader_parameter(&"head", _ground.at(px))
	b.set_shader_parameter(&"back", Vector3(0.0, BEAM, 0.0))
	b.set_shader_parameter(&"hue", hue)
	_lamp.position = _ground.at(px, 14.0)
	_lamp.light_energy = 1.3


## Where it comes from: behind player `me` as seen from where it lands (`end`), so high that it goes OVER them.
static func _start(end: Vector3, me: Vector3) -> Vector3:
	var way: Vector3 = (me - end) * Vector3(1, 0, 1)
	var far: float = maxf(way.length(), 8.0)
	var dir: Vector3 = way.normalized() if way.length() > 0.5 else Vector3(-0.8, 0.0, -0.6)
	return end + dir * (far + PAST) + Vector3(0.0, OVER * (far + PAST) / far, 0.0)


## Where one sets out that is to be seen from the first: in the picture of `view` px that camera `look` has of player `me`, away from where it lands (`end`),
## as high as the others go over him.
static func within(look: MapCam, view: Vector2, end: Vector3, me: Vector3) -> Vector3:
	var way: Vector2 = Vector2(end.x - me.x, end.z - me.z)
	var dir: Vector2 = way.normalized() if way.length() > 0.5 else Vector2(0.8, 0.6)
	var out: float = CliOptions.current().test_shower_out
	return me + look.over(view, Vector2(-dir.x, dir.y) * (out if out >= 0.0 else SETS_OUT), OVER)
