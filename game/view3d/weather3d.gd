class_name Weather3D
extends Node3D
## View only: the rain over the surface (Weather): streaks that fall round the look (rain.gdshader moves them), splashes where
## drops meet the ground and feet come down in the water that stands there, sheets of fog,
## and in a wind lines that run with it and leaves along the ground. The wet ground and its puddles are ground.gdshader's (`wet`), the wind in grass and trees card's and solid's (`gale`); how
## the light, the fog and the leaves change is View3D's.

## PROVISIONAL (by eye), all of these: the streaks there are in full rain, the splashes at once and how many come a second, how far from the look (units).
const STREAKS: int = 900
const STREAKS_FINE: int = 2200  ## in a picture of whole dots, where one is a quarter as wide (rain.gdshader)
const GUSTS: int = 26
const GUST_PIECES: int = 18
## A wind under this is the rain's own: no lines, no leaves along the ground.
const BLOWS_AT: float = 0.4
const LEAVES: int = 150
## PROVISIONAL (by eye), where the picture is of whole dots: so many, about two in five of which are seen (speck.gdshader's `flocks`), as fast as a front (units in a
## second), for so long, from so far round a place upwind of the picture's middle.
const LEAVES_IN_FRONTS: int = 700
const FRONT_SPEED: Vector2 = Vector2(5.0, 7.0)
const FRONT_SEC: float = 3.0
const FRONT_BOX: Vector3 = Vector3(14.0, 0.5, 12.0)
const SPLASHES: int = 240  ## in full rain enough for some hundred wet steps a second: none is taken anew before its LASTS_FOOT (splash.gdshader) is over
const MOST_DUE: float = 37.5  ## and of the rain's no more than so many in one picture
const SPLASHES_A_SECOND: float = 430.0
const SPLASH_REACH: Vector2 = Vector2(17.0, 15.0)
## How high the drops fly that a foot throws up (splash.gdshader), how far ahead of his middle it comes down and how far to one side and then the other (px); who came
## further than this in one picture was put there.
const FOOT_HIGH: Vector2 = Vector2(2.4, 3.4)
const FOOT_AHEAD: float = 4.0
const FOOT_ASIDE: float = 1.5
const FOOT_LEAP: float = 48.0
## The sheets of fog: how high each lies (units), and the fog's colour by day and by night. A picture of whole dots has one instead that is laid over it all
## (fog_dots.gdshader), in the turn of what is half clear after what lies on the ground (our rings, the pools, FootShade3D) and before burning ground, flames and the lamps' light.
const SHEETS: Array[float] = [0.35, 1.3]
const DOTS_TURN: float = -12.0
const FOG: Color = Color(0.84, 0.87, 0.9)
const FOG_NIGHT: Color = Color(0.17, 0.2, 0.3)
## The rain's colour by day and by night.
const TONE: Color = Color(0.74, 0.82, 0.93)
const TONE_NIGHT: Color = Color(0.36, 0.43, 0.6)

var streaks: MultiMeshInstance3D
var splashes: MultiMeshInstance3D
var gusts: MultiMeshInstance3D
var leaves: GPUParticles3D
var sheets: Array[MeshInstance3D] = []
var _rain: ShaderMaterial
var _splash: ShaderMaterial
var _gust: ShaderMaterial
var _now: float = 1.0
## The ground's heights for the fog, made when it first comes, and where they lie (units, x and z).
var _land: ImageTexture
var _land_at: Rect2
var _next: int = 0
var _due: float = 0.0
## Who walks on this land (Cards3D.walkers): where each was (x, y) and how far he has come since his last step (z), and which foot is next.
var _walks: Dictionary[int, Vector3] = {}
var _left: bool = false
## Where the last foot came down in water (world px; tests read it).
var waded: Vector2 = Vector2.INF
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	name = &"Weather3D"
	_rain = _material("res://view3d/rain.gdshader")
	_splash = _material("res://view3d/splash.gdshader")
	_gust = _material("res://view3d/gust.gdshader")
	var fine: bool = MapCam.now.dotted
	var falls: int = STREAKS_FINE if fine else STREAKS
	streaks = many(falls, _rain, _corners())
	splashes = many(SPLASHES, _splash, _corners())
	gusts = many(GUSTS, _gust, _strip())
	for n: Node3D in [streaks, splashes, gusts]:
		add_child(n)
	_build_leaves()
	if fine:
		sheets.append(_over_all())
	for i: int in 0 if fine else SHEETS.size():
		var q: PlaneMesh = PlaneMesh.new()
		q.size = Vector2(70.0, 80.0)
		q.subdivide_width = 69
		q.subdivide_depth = 79
		var one: MeshInstance3D = MeshInstance3D.new()
		one.mesh = q
		one.material_override = _material("res://view3d/fog.gdshader")
		(one.material_override as ShaderMaterial).set_shader_parameter(&"turn", float(i))
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one.visible = false
		add_child(one)
		sheets.append(one)
	_rng.seed = 5
	for i: int in falls:
		streaks.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		streaks.multimesh.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), (i + 0.5) / falls))
	for i: int in GUSTS:
		gusts.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		gusts.multimesh.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), (i + 0.5) / GUSTS))
	for i: int in SPLASHES:
		splashes.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		splashes.multimesh.set_instance_custom_data(i, Color(-10.0, 0.0, 0.0, 0.0))


func _over_all() -> MeshInstance3D:
	var one: MeshInstance3D = MeshInstance3D.new()
	one.mesh = QuadMesh.new()
	one.material_override = _material("res://view3d/fog_dots.gdshader")
	one.custom_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)  # the picture is about it, wherever its corners are put
	one.sorting_offset = DOTS_TURN
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	one.visible = false
	add_child(one)
	return one


static func _material(path: String) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = View3D.shader(path)
	return m


## A quad, its corners as UVs from its middle: the shaders put it.
static func _corners() -> Array:
	return _mesh_of([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])


## A line in GUST_PIECES pieces: UV.x along it, UV.y its side.
static func _strip() -> Array:
	var uv: PackedVector2Array = []
	for i: int in GUST_PIECES:
		var a: float = i / float(GUST_PIECES)
		var b: float = (i + 1) / float(GUST_PIECES)
		uv.append_array([Vector2(a, -0.5), Vector2(b, -0.5), Vector2(b, 0.5), Vector2(a, -0.5), Vector2(b, 0.5), Vector2(a, 0.5)])
	return _mesh_of(uv)


static func _mesh_of(uv: PackedVector2Array) -> Array:
	var pos: PackedVector3Array = []
	pos.resize(uv.size())
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_TEX_UV] = uv
	return arr


## `n` of the shape `arr` that shader `m` puts where they are; hidden.
static func many(n: int, m: ShaderMaterial, arr: Array) -> MultiMeshInstance3D:
	var a: ArrayMesh = ArrayMesh.new()
	a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	a.surface_set_material(0, m)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = a
	mm.instance_count = n
	var out: MultiMeshInstance3D = MultiMeshInstance3D.new()
	out.multimesh = mm
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 2e3, 2e5))  # the shaders put them round the look
	out.visible = false
	return out


## Leaves the wind drives along the ground (those that fall from the trees are View3D's).
func _build_leaves() -> void:
	var fine: bool = MapCam.now.dotted
	leaves = View3D._specks(LEAVES_IN_FRONTS if fine else LEAVES, FRONT_SEC if fine else 4.5, 0.13, Color(0.78, 0.4, 0.13, 1.0), View3D.Bit.BLOWN)
	var m: ParticleProcessMaterial = leaves.process_material
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = FRONT_BOX if fine else Vector3(18.0, 0.5, 17.0)
	m.direction = Vector3(1.0, 0.04 if fine else 0.12, 0.0)
	m.spread = 9.0
	m.initial_velocity_min = FRONT_SPEED.x if fine else 3.0
	m.initial_velocity_max = FRONT_SPEED.y if fine else 6.0
	m.gravity = Vector3(0.0, -0.1, 0.0)
	m.turbulence_enabled = not fine  # it slows them, thirty times a second, till they hang in the air and the fronts run over them
	m.turbulence_noise_strength = 0.7
	m.turbulence_noise_scale = 2.0
	m.turbulence_influence_min = 0.02
	m.turbulence_influence_max = 0.09
	leaves.visibility_aabb = AABB(Vector3(-45, -5, -30), Vector3(90, 14, 60))
	leaves.emitting = false
	if fine:
		leaves.process_mode = Node.PROCESS_MODE_ALWAYS  # as the fronts, which no pause stops
	add_child(leaves)
	View3D.hold("driven leaves", m)


## How high `ground` is, a px of the picture to a unit: the village and as far round it as its heights run out.
func _heights(ground: Ground3D) -> Image:
	var px: Rect2 = Rect2(ground.origin, ground.size).grow(Ground3D.FADE_PX)
	var from: Vector2i = Vector2i((px.position * Vector2(1.0, 1.0 / Ground3D.A) * Ground3D.PX).floor())
	var to: Vector2i = Vector2i((px.end * Vector2(1.0, 1.0 / Ground3D.A) * Ground3D.PX).ceil())
	_land_at = Rect2(from, to - from)
	var img: Image = Image.create_empty(to.x - from.x, to.y - from.y, false, Image.FORMAT_RF)
	for y: int in img.get_height():
		for x: int in img.get_width():
			img.set_pixel(x, y, Color(ground.bed(Ground3D.px_of(Vector3(from.x + x + 0.5, 0.0, from.y + y + 0.5))), 0.0, 0.0))
	return img


## One frame: `look` is the ground in the middle of the picture, `dark` how much of the night there is.
func follow(w: Weather, ground: Ground3D, look: Vector3, dark: float, delta: float) -> void:
	for i: int in sheets.size():
		sheets[i].visible = w.fog > 0.0 and (i == 0 or not View3D.cheap())
		if sheets[i].visible:
			sheets[i].position = look.round() + Vector3(0.0, SHEETS[i], 0.0)  # its corners stay on the same places as one walks
			var m: ShaderMaterial = sheets[i].material_override
			if _land == null:
				_land = ImageTexture.create_from_image(_heights(ground))
			m.set_shader_parameter(&"land", _land)
			m.set_shader_parameter(&"land_at", Vector4(_land_at.position.x, _land_at.position.y, _land_at.size.x, _land_at.size.y))
			m.set_shader_parameter(&"much", w.fog)
			m.set_shader_parameter(&"tone", FOG.lerp(FOG_NIGHT, dark))
			if MapCam.now.dotted:
				m.set_shader_parameter(&"thrifty", View3D.cheap())
	var blows: float = clampf((w.wind - BLOWS_AT) / (1.0 - BLOWS_AT), 0.0, 1.0)
	gusts.visible = blows > 0.0 and not MapCam.now.dotted  # in whole dots a thin line over half of the picture was a scratch on it: there the leaves say it
	leaves.emitting = blows > 0.0
	if blows > 0.0:
		_gust.set_shader_parameter(&"look", look)
		_gust.set_shader_parameter(&"much", blows)
		_gust.set_shader_parameter(&"tone", Color.WHITE.lerp(Color(0.5, 0.58, 0.8), dark))
		leaves.position = look + Vector3(-9.0, 1.2, 0.0)
		leaves.amount_ratio = maxf(blows, 0.05)
	streaks.visible = w.rain > 0.0
	splashes.visible = w.rain > 0.0 or w.damp > 0.0 and MapCam.now.dotted
	if not splashes.visible:
		return
	var tone: Color = TONE.lerp(TONE_NIGHT, dark)
	_splash.set_shader_parameter(&"tone", tone)
	_now += delta
	_splash.set_shader_parameter(&"now", _now)
	if w.rain <= 0.0:
		return
	_rain.set_shader_parameter(&"look", look)
	_rain.set_shader_parameter(&"much", w.rain)
	_rain.set_shader_parameter(&"tone", tone)
	_due = minf(_due + delta * SPLASHES_A_SECOND * w.rain, MOST_DUE)
	while _due >= 1.0:
		_due -= 1.0
		var px: Vector2 = Ground3D.px_of(look + Vector3(_rng.randf_range(-1.0, 1.0) * SPLASH_REACH.x, 0.0, _rng.randf_range(-1.0, 1.0) * SPLASH_REACH.y)).floor()
		_throw(px, _rng.randf_range(1.0, 3.4), 0.0, ground)


func _throw(px: Vector2, high: float, foot: float, ground: Ground3D) -> void:
	splashes.multimesh.set_instance_transform(_next, Transform3D(Basis.IDENTITY, ground.at(px, 0.3)))
	splashes.multimesh.set_instance_custom_data(_next, Color(_now, high, foot, 0.0))
	_next = (_next + 1) % SPLASHES


## After follow(), where the picture is in whole dots: each step of `feet` (Cards3D.walkers) in standing water throws some of it up. `bars`: Town3D's.
func wade(feet: Dictionary[int, Vector2], data: WorldData, damp: float, bars: Image, ground: Ground3D) -> void:
	if damp <= 0.0:
		_walks.clear()
		return
	for id: int in _walks.keys():
		if not feet.has(id):
			_walks.erase(id)
	for id: int in feet:
		var at: Vector2 = feet[id]
		var was: Vector3 = _walks.get(id, Vector3(at.x, at.y, 0.0))
		var way: Vector2 = at - Vector2(was.x, was.y)
		var come: float = was.z + way.length() if way.length() < FOOT_LEAP else 0.0
		if come >= Config.STEP_PX:
			come = 0.0
			_left = not _left
			way = way.normalized()
			var foot: Vector2 = at + way * FOOT_AHEAD + way.orthogonal() * (FOOT_ASIDE if _left else -FOOT_ASIDE)
			if Puddles.stands(data, foot, damp, bars):
				waded = foot
				_throw(foot, _rng.randf_range(FOOT_HIGH.x, FOOT_HIGH.y), 1.0, ground)
		_walks[id] = Vector3(at.x, at.y, come)
