class_name Fx
extends Node3D
## Skill show (branch feat/skill-show, not for main): the means the pictured skills are made of. View only: light, solids and specks in the 3D
## view, and hits on the foes that the show itself put there.

const PX: float = Ground3D.PX
const BEAM: String = "res://show/beam.gdshader"
const GOLD: Vector3 = Vector3(1.7, 1.15, 0.42)
const IVORY: Color = Color(1.0, 0.95, 0.8)

## The show is filmed nearer than the game is played (units).
const CLOSE: float = 6.0

enum Mark { CIRCLE, SHOCK, CRACKS, POOL, WHEEL }
enum Beam { PILLAR, SHAFTS, STREAK, SLASH, GLOW }

var main: Main
var view: View3D
var ground: Ground3D
var arena: Arena
var foes: Array[HereticSim] = []
var held: bool = false
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var dim_to: float = 1.0
var _dim: float = 1.0
var _shake: float = 0.0
var push: Vector3 = Vector3.ZERO  # the camera, beside where the game has it (units)
var zoom: float = 0.0  # nearer (units)
var warm: float = 0.0  # a dawn of its own (0..1)
var pulse: float = 0.0
var _sun: Vector2 = Vector2.ZERO  # the sun's and the shade's strength as the hour has them
var _hour: float = -9.0
var _sun_hue: Color
static var _mats: Dictionary[String, Material] = {}


func setup(m: Main) -> void:
	main = m
	view = View3D.live
	ground = view.ground
	arena = m.arenas[m.current_map]
	process_priority = 20
	rng.seed = 7
	view.add_child(self)


func _process(delta: float) -> void:
	if view._hour != _hour:
		_hour = view._hour
		_sun = Vector2(view.sun.light_energy, view.env.ambient_light_energy)
		_sun_hue = view.sun.light_color
	_dim = lerpf(_dim, dim_to, 1.0 - exp(-delta * 9.0))
	view.sun.light_energy = _sun.x * _dim + warm * 1.5
	view.sun.light_color = _sun_hue.lerp(Color(1.0, 0.8, 0.5), warm)
	view.env.ambient_light_energy = _sun.y * lerpf(0.25, 1.0, _dim) * (1.0 + pulse) + warm * 0.5
	pulse = move_toward(pulse, 0.0, delta * 7.0)
	_shake = maxf(_shake - delta * 1.7, 0.0)
	view.cam.position += push - view.cam.basis.z * (zoom + CLOSE)
	view.cam.h_offset += roundf(rng.randf_range(-1.0, 1.0) * _shake * 6.0) * PX
	view.cam.v_offset += roundf(rng.randf_range(-1.0, 1.0) * _shake * 6.0) * PX


func _physics_process(_delta: float) -> void:
	for h: HereticSim in foes:
		if held and h.alive():
			h.stun_ticks = 2


# --- time, camera, foes ------------------------------------------------------------------------------------------------------------------

func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


## Tween of property `path` of `of` to `to`; ease out unless `how`.
func ease_to(of: Object, path: NodePath, to: Variant, sec: float, how: Tween.TransitionType = Tween.TRANS_CUBIC, way: Tween.EaseType = Tween.EASE_OUT) -> Tween:
	var t: Tween = create_tween()
	t.tween_property(of, path, to, sec).set_trans(how).set_ease(way)
	return t


## Instance uniform `key` of `n` from `a` to `b`.
func run(n: GeometryInstance3D, key: StringName, a: float, b: float, sec: float, after: float = 0.0, way: Tween.EaseType = Tween.EASE_OUT) -> Tween:
	n.set_instance_shader_parameter(key, a)
	var t: Tween = n.create_tween()  # it ends with what it changes
	if after > 0.0:
		t.tween_interval(after)
	t.tween_method(func(v: float) -> void: n.set_instance_shader_parameter(key, v), a, b, sec).set_trans(Tween.TRANS_CUBIC).set_ease(way)
	return t


## Turns `n` so that its upright lies along `way` (a unit vector), its face to the viewer as far as it goes.
func along(n: Node3D, way: Vector3) -> void:
	var big: Vector3 = n.scale
	var side: Vector3 = way.cross(view.cam.global_basis.z).normalized()
	n.basis = Basis(side, way, side.cross(way)).scaled_local(big)


func drop(n: Node, sec: float) -> void:
	get_tree().create_timer(sec).timeout.connect(n.queue_free)


func shake(k: float) -> void:
	_shake = maxf(_shake, k)


func strike(near: Vector2, reach_px: float, damage: int = 60) -> void:
	for h: HereticSim in foes:
		if h.alive() and ((h.pos - near) * Vector2(1.0, 1.0 / Ground3D.A)).length() <= reach_px:
			arena.hit_heretic(h, damage)


func foe(at: Vector2, kind: StringName = HereticSim.KNIFE) -> HereticSim:
	var h: HereticSim = arena.spawn_heretic(at, kind)
	foes.append(h)
	return h


## The player raises his hand, swings or shoots toward world px `to`.
func pose(anim: int, to: Vector2) -> void:
	var p: Player = main.player
	p.test_aim = to - p.sim_position
	p.facing = Aim.facing(to - p.sim_position, p.facing)
	p.action_anim = -1
	p.aim_point = to
	p.start_action(anim)


# --- light -------------------------------------------------------------------------------------------------------------------------------

func shader(path: String) -> ShaderMaterial:
	if not _mats.has(path):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load(path) as Shader
		_mats[path] = m
	return _mats[path] as ShaderMaterial


func lamp(at: Vector3, hue: Color, energy: float, reach: float, sec: float = 0.0, shadow: bool = false) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = hue
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.shadow_enabled = shadow
	l.position = at
	add_child(l)
	if sec > 0.0:
		ease_to(l, ^"light_energy", 0.0, sec, Tween.TRANS_QUAD, Tween.EASE_IN)
		drop(l, sec)
	return l


## Light on the ground round world px `at`.
func mark(kind: Mark, at: Vector2, reach: float, hue: Vector3) -> MeshInstance3D:
	var n: MeshInstance3D = MeshInstance3D.new()
	var q: PlaneMesh = PlaneMesh.new()
	q.size = Vector2.ONE * reach * 2.1
	n.mesh = q
	n.material_override = shader("res://show/ground.gdshader")
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = ground.at(at) + Vector3(0.0, 0.04, 0.0)
	n.set_instance_shader_parameter(&"mid", n.position)
	n.set_instance_shader_parameter(&"kind", kind)
	n.set_instance_shader_parameter(&"reach", reach)
	n.set_instance_shader_parameter(&"hue", hue)
	add_child(n)
	return n


func shock(at: Vector2, reach: float, hue: Vector3, sec: float = 0.55) -> void:
	var n: MeshInstance3D = mark(Mark.SHOCK, at, reach, hue)
	run(n, &"grow", 0.05, 1.0, sec)
	run(n, &"there", 1.0, 0.0, sec * 0.6, sec * 0.4)
	drop(n, sec + 0.05)


## Upright light with its foot at `foot`.
func beam(kind: Beam, foot: Vector3, size: Vector2, hue: Vector3) -> MeshInstance3D:
	var n: MeshInstance3D = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = size
	if kind != Beam.SLASH and kind != Beam.GLOW:
		q.center_offset = Vector3(0.0, size.y / 2.0, 0.0)
	n.mesh = q
	n.material_override = shader(BEAM)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = foot
	n.set_instance_shader_parameter(&"kind", kind)
	n.set_instance_shader_parameter(&"size", size)
	n.set_instance_shader_parameter(&"hue", hue)
	add_child(n)
	return n


func pillar(foot: Vector3, wide: float, high: float, hue: Vector3, sec: float) -> void:
	var n: MeshInstance3D = beam(Beam.PILLAR, foot, Vector2(wide, high), hue)
	run(n, &"grow", 0.0, 1.0, sec * 0.15)
	run(n, &"there", 1.0, 0.0, sec * 0.8, sec * 0.2, Tween.EASE_IN)
	drop(n, sec + 0.05)


## `n` bits flying from `at`: hue over 1 glows. `o`: up (speed up), out (sideways), box (Vector3), g (gravity), size (px), solid (lit stone).
func bits(at: Vector3, n: int, hue: Color, life: float, o: Dictionary = {}) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.one_shot = not o.has("stay")
	p.explosiveness = _num(o, "burst", 0.95)
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-14, -4, -14), Vector3(28, 24, 28))
	var m: ParticleProcessMaterial = ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	var box: Vector3 = o.get("box", Vector3(0.2, 0.2, 0.2))
	m.emission_box_extents = box
	m.direction = o.get("dir", Vector3.UP)
	m.spread = _num(o, "spread", 60.0)
	m.initial_velocity_min = _num(o, "slow", 1.0)
	m.initial_velocity_max = _num(o, "fast", 6.0)
	var wind: Vector3 = o.get("wind", Vector3.ZERO)
	m.gravity = Vector3(0.0, _num(o, "g", -9.0), 0.0) + wind
	m.damping_min = _num(o, "damp", 0.0)
	m.damping_max = _num(o, "damp", 0.0)
	m.radial_accel_min = _num(o, "radial", 0.0)
	m.radial_accel_max = _num(o, "radial", 0.0)
	m.scale_min = 0.6
	m.scale_max = 1.5
	var c: Curve = Curve.new()
	c.add_point(Vector2(0.0, 1.0))
	c.add_point(Vector2(0.6, 0.9))
	c.add_point(Vector2(1.0, 0.0))
	var ct: CurveTexture = CurveTexture.new()
	ct.curve = c
	m.scale_curve = ct
	m.color = hue
	m.hue_variation_min = -_num(o, "vary", 0.02)
	m.hue_variation_max = _num(o, "vary", 0.02)
	p.process_material = m
	var b: BoxMesh = BoxMesh.new()
	b.size = Vector3.ONE * _num(o, "size", 1.6) * PX
	b.material = _bit_mat(o.has("solid"))
	p.draw_pass_1 = b
	p.position = at
	add_child(p)
	if p.one_shot:
		p.finished.connect(p.queue_free)
		p.restart()
	return p


## No more of them; what flies ends its way.
func still(p: GPUParticles3D) -> void:
	p.emitting = false
	drop(p, p.lifetime + 0.1)


static func _bit_mat(lit: bool) -> StandardMaterial3D:
	var id: String = "bits_lit" if lit else "bits"
	if not _mats.has(id):
		var s: StandardMaterial3D = StandardMaterial3D.new()
		s.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if lit else BaseMaterial3D.SHADING_MODE_UNSHADED
		s.vertex_color_use_as_albedo = true
		s.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_mats[id] = s
	return _mats[id] as StandardMaterial3D


static func _num(o: Dictionary, key: String, other: float) -> float:
	var v: float = o.get(key, other)
	return v


func dust(at: Vector3, n: int, box: Vector3, hue: Color = Color(0.5, 0.42, 0.33)) -> void:
	bits(at, n, hue, 0.9, {"box": box, "size": 3.4, "g": 0.6, "slow": 0.6, "fast": 2.6, "spread": 85.0, "damp": 2.0, "solid": true})


# --- solids ------------------------------------------------------------------------------------------------------------------------------

func solid(m: Mesh, at: Vector3, big: float = 1.0) -> MeshInstance3D:
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = m
	n.material_override = shader("res://show/solid.gdshader")
	n.position = at
	n.scale = Vector3.ONE * big
	add_child(n)
	return n


func look(n: GeometryInstance3D, glow: float, rim: Vector3 = Vector3.ZERO, tint: Vector3 = Vector3.ONE) -> void:
	n.set_instance_shader_parameter(&"glow", glow)
	n.set_instance_shader_parameter(&"rim", rim)
	n.set_instance_shader_parameter(&"tint", tint)


## `n` falls apart into light and is gone.
func melt(n: GeometryInstance3D, sec: float, after: float = 0.0) -> void:
	run(n, &"gone", 0.0, 1.0, sec, after, Tween.EASE_IN)
	drop(n, sec + after + 0.05)


class Maker:
	var pos: PackedVector3Array = []
	var nrm: PackedVector3Array = []
	var col: PackedColorArray = []
	var uv2: PackedVector2Array = []

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, hue: Color, hue2: Color = Color(-1, 0, 0), along: float = 0.0) -> void:
		var low: Color = hue2 if hue2.r >= 0.0 else hue
		tri(a, b, c, hue, hue, low, along)
		tri(a, c, d, hue, low, low, along)

	func tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, along: float = 0.0) -> void:
		var n: Vector3 = (c - a).cross(b - a).normalized()
		for v: Vector3 in [a, b, c] as Array[Vector3]:
			pos.append(v)
			nrm.append(n)
			uv2.append(Vector2(along, 0.0))
		for h: Color in [ca, cb, cc] as Array[Color]:
			col.append(Color(h.srgb_to_linear(), h.a))

	## Round, not faceted: corners in one place share the way they face.
	func smooth() -> void:
		var sum: Dictionary[Vector3, Vector3] = {}
		for i: int in pos.size():
			var k: Vector3 = pos[i].snappedf(0.001)
			sum[k] = sum.get(k, Vector3.ZERO) + nrm[i]
		for i: int in pos.size():
			nrm[i] = sum[pos[i].snappedf(0.001)].normalized()

	func done() -> ArrayMesh:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pos
		arr[Mesh.ARRAY_NORMAL] = nrm
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		var m: ArrayMesh = ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m


## A picture of letters as px that are cubes: its foot in the middle of the lowest row. `pal`: letter -> colour (its alpha: how much it glows).
static func voxels(rows: PackedStringArray, pal: Dictionary, deep: float = 2.0, half: bool = false) -> ArrayMesh:
	var full: PackedStringArray = []
	for r: String in rows:  # `half`: the left half with the middle column last
		full.append(r + r.substr(0, r.length() - 1).reverse() if half else r)
	var w: int = full[0].length()
	var h: int = full.size()
	var m: Maker = Maker.new()
	var at: Callable = func(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < w and y < h and pal.has(full[y][x])
	var z: float = deep / 2.0 * PX
	for y: int in h:
		for x: int in w:
			if not at.call(x, y):
				continue
			var hue: Color = pal[full[y][x]]
			var l: float = (x - w / 2.0) * PX
			var r2: float = l + PX
			var t: float = (h - y) * PX
			var b: float = t - PX
			m.quad(Vector3(l, t, z), Vector3(r2, t, z), Vector3(r2, b, z), Vector3(l, b, z), hue)
			m.quad(Vector3(r2, t, -z), Vector3(l, t, -z), Vector3(l, b, -z), Vector3(r2, b, -z), hue)
			var dark: Color = Color(hue.darkened(0.25), hue.a)
			if not at.call(x, y - 1):
				m.quad(Vector3(l, t, -z), Vector3(r2, t, -z), Vector3(r2, t, z), Vector3(l, t, z), Color(hue.lightened(0.2), hue.a))
			if not at.call(x, y + 1):
				m.quad(Vector3(l, b, z), Vector3(r2, b, z), Vector3(r2, b, -z), Vector3(l, b, -z), dark)
			if not at.call(x - 1, y):
				m.quad(Vector3(l, t, -z), Vector3(l, t, z), Vector3(l, b, z), Vector3(l, b, -z), dark)
			if not at.call(x + 1, y):
				m.quad(Vector3(r2, t, z), Vector3(r2, t, -z), Vector3(r2, b, -z), Vector3(r2, b, z), dark)
	return m.done()


## A turned solid: `profile` rows of (radius, height) from the foot up (units), a colour for each row. `soft`: lit round, no facets.
static func turned(profile: PackedVector2Array, hues: PackedColorArray, sides: int, wild: float = 0.0, seed_: int = 1, soft: bool = false) -> ArrayMesh:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = seed_
	var rings: Array[PackedVector3Array] = []
	for i: int in profile.size():
		var ring: PackedVector3Array = []
		for s: int in sides:
			var a: float = TAU * s / sides
			var k: float = profile[i].x * (1.0 + r.randf_range(-wild, wild))
			ring.append(Vector3(cos(a) * k, profile[i].y * (1.0 + r.randf_range(-wild, wild) * 0.3), sin(a) * k))
		rings.append(ring)
	var m: Maker = Maker.new()
	for i: int in range(1, rings.size()):
		for s: int in sides:
			var e: int = (s + 1) % sides
			m.quad(rings[i][e], rings[i][s], rings[i - 1][s], rings[i - 1][e], hues[i], hues[i - 1])
	if soft:
		m.smooth()
	return m.done()


## A tooth of rock, `high` units, that leans.
static func spire(high: float, wide: float, low: Color, top: Color, seed_: int) -> ArrayMesh:
	var p: PackedVector2Array = [Vector2(wide, 0.0), Vector2(wide * 0.82, high * 0.3), Vector2(wide * 0.55, high * 0.62), Vector2(wide * 0.24, high * 0.88), Vector2(0.01, high)]
	return turned(p, [low, low.lerp(top, 0.35), low.lerp(top, 0.7), top, top.lightened(0.15)], 6, 0.2, seed_)


static func crystal(high: float, wide: float, hue: Color, seed_: int) -> ArrayMesh:
	var p: PackedVector2Array = [Vector2(wide * 0.7, 0.0), Vector2(wide, high * 0.25), Vector2(wide * 0.86, high * 0.74), Vector2(0.01, high)]
	return turned(p, [hue.darkened(0.45), hue, hue.lightened(0.2), hue.lightened(0.75)], 6, 0.1, seed_)


## A vine through `pts`; the solid shader's `grown` runs along it.
static func vine(pts: PackedVector3Array, thick: float, low: Color, tip: Color) -> ArrayMesh:
	var m: Maker = Maker.new()
	var n: int = pts.size()
	for i: int in n - 1:
		var k: float = float(i) / n
		var way: Vector3 = (pts[i + 1] - pts[i]).normalized()
		var side: Vector3 = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
		var up: Vector3 = side.cross(way)
		var a: float = thick * (1.0 - k * 0.8)
		var b: float = thick * (1.0 - (k + 1.0 / n) * 0.8)
		for s: int in 5:
			var u: Vector3 = side * cos(TAU * s / 5.0) + up * sin(TAU * s / 5.0)
			var v: Vector3 = side * cos(TAU * (s + 1) / 5.0) + up * sin(TAU * (s + 1) / 5.0)
			m.quad(pts[i + 1] + v * b, pts[i + 1] + u * b, pts[i] + u * a, pts[i] + v * a, low.lerp(tip, k), Color(-1, 0, 0), k)
	return m.done()


## Where the 3D view has world px `at`, `up` units over the ground.
func over(at: Vector2, up: float = 0.0) -> Vector3:
	return ground.at(at) + Vector3(0.0, up, 0.0)


## World px that lie `off` units (x, z) from world px `from`.
static func beside(from: Vector2, off: Vector2) -> Vector2:
	return from + Vector2(off.x, off.y * Ground3D.A) / PX
