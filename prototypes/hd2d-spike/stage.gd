class_name Stage
extends Node3D
## The village itself: ground with its real heights, the solids, the pond, the lights of day and night, and what drifts in the air.

var map: GroundMap
var sc: Dictionary = {}
var env: Environment
var sun: DirectionalLight3D
var altar_light: OmniLight3D
var near_light: OmniLight3D  # a faint one the hero carries, so that he is never lost in the dark
var warm: Array[OmniLight3D] = []
var flames: Array[MeshInstance3D] = []
var sails: Node3D
var fireflies: GPUParticles3D
var solid_mat: ShaderMaterial
var meshes: Dictionary[String, ArrayMesh] = {}
var night: float = 0.0  # 0 day .. 1 night
var _spin: Vector3 = Vector3.BACK


func build() -> void:
	sc = JSON.parse_string(FileAccess.get_file_as_string("res://data/scene.json"))
	map = GroundMap.new(sc)
	solid_mat = ShaderMaterial.new()
	solid_mat.shader = preload("res://shaders/solid.gdshader")
	solid_mat.set_shader_parameter(&"atlas", preload("res://art/atlas.png"))
	_load_meshes()
	_ground()
	for e: Array in sc["inst"]:
		var n: MeshInstance3D = solid(e[0])
		n.position = Vector3(e[1] / 16.0, e[3] / 16.0, e[2] / map.a / 16.0)
		if e[0] == "altar":
			n.layers = 2  # its own candles throw no shadow of it
		if e[0] == "plants":
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if e[4] == 1 and not Rect2(-90, -70, map.size.x + 180, map.size.y + 150).has_point(Vector2(e[1], e[2])):
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # far wood: its own dark leaves are enough
	_pond()
	_sails()
	_air()
	_lights()
	set_night(0.0)


func solid(key: String) -> MeshInstance3D:
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = meshes[key]
	add_child(n)
	return n


func _load_meshes() -> void:
	var b: PackedByteArray = FileAccess.get_file_as_bytes("res://data/models.bin")
	var info: Dictionary = sc["meshes"]
	for key: String in info:
		var at: int = info[key]["at"]
		var n: int = info[key]["verts"]
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b.slice(at, at + n * 12).to_vector3_array()
		at += n * 12
		arr[Mesh.ARRAY_NORMAL] = b.slice(at, at + n * 12).to_vector3_array()
		at += n * 12
		arr[Mesh.ARRAY_TEX_UV] = b.slice(at, at + n * 8).to_vector2_array()
		at += n * 8
		arr[Mesh.ARRAY_TEX_UV2] = b.slice(at, at + n * 8).to_vector2_array()
		at += n * 8
		var tint: PackedFloat32Array = b.slice(at, at + n * 4).to_float32_array()
		at += n * 4
		var col: PackedColorArray = PackedColorArray()
		col.resize(n)
		for i: int in n:
			col[i] = Color(tint[i], tint[i], tint[i])
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_INDEX] = b.slice(at, at + int(info[key]["tris"]) * 12).to_int32_array()
		var m: ArrayMesh = ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, solid_mat)
		meshes[key] = m


## The floor: 4 px squares inside the village, 32 px ones out to the horizon.
func _ground() -> void:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://shaders/ground.gdshader")
	mat.set_shader_parameter(&"village", preload("res://art/ground.png"))
	mat.set_shader_parameter(&"meadow", preload("res://art/grass_macro.png"))
	mat.set_shader_parameter(&"size", map.size)
	mat.set_shader_parameter(&"map_at", Vector2(sc["map_at"][0], sc["map_at"][1]))
	_floor_part(Rect2i(0, 0, int(map.size.x), int(map.size.y)), 4, Rect2i(), mat)
	_floor_part(Rect2i(-960, -960, 2752, 2496), 32, Rect2i(0, 0, int(map.size.x), int(map.size.y)), mat)


func _floor_part(r: Rect2i, d: int, hole: Rect2i, mat: Material) -> void:
	var w: int = r.size.x / d
	var h: int = r.size.y / d
	var pos: PackedVector3Array = PackedVector3Array()
	var nrm: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	for j: int in h + 1:
		for i: int in w + 1:
			var p: Vector2 = Vector2(r.position + Vector2i(i, j) * d)
			pos.append(map.world(p))
			uv.append(p)
			var dx: float = map.height(p + Vector2(4, 0)) - map.height(p - Vector2(4, 0))
			var dy: float = map.height(p + Vector2(0, 4)) - map.height(p - Vector2(0, 4))
			nrm.append(Vector3(-dx / 0.5, 1.0, -dy / (0.5 / map.a)).normalized())
	for j: int in h:
		for i: int in w:
			if hole.has_area() and hole.encloses(Rect2i(r.position + Vector2i(i, j) * d, Vector2i(d, d))):
				continue
			var o: int = j * (w + 1) + i
			idx.append_array([o, o + 1, o + w + 2, o, o + w + 2, o + w + 1])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = m
	add_child(n)


func _pond() -> void:
	var n: MeshInstance3D = MeshInstance3D.new()
	var q: PlaneMesh = PlaneMesh.new()
	q.size = Vector2(13.0, 13.5)
	n.mesh = q
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://shaders/water.gdshader")
	n.material_override = m
	n.position = Vector3(46.3, -0.13, 31.4 / map.a)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


func _sails() -> void:
	var d: Dictionary = sc["sails"]
	sails = Node3D.new()
	sails.position = Vector3(d["x"] / 16.0, d["z"] / 16.0, d["y"] / map.a / 16.0)
	add_child(sails)
	var n: MeshInstance3D = solid("sails")
	remove_child(n)
	sails.add_child(n)
	var t: float = deg_to_rad(d["turn"])
	_spin = Vector3(-sin(t), 0.0, cos(t))


func _air() -> void:
	# chimney smoke: soft square puffs
	for s: Array in sc["smoke"]:
		var p: GPUParticles3D = _specks(26, 5.5, 0.34, Color(0.86, 0.8, 0.76, 0.42))
		p.position = Vector3(s[0] / 16.0, s[2] / 16.0, s[1] / map.a / 16.0)
		var m: ParticleProcessMaterial = p.process_material
		m.direction = Vector3(0.45, 1.0, 0.0)
		m.spread = 9.0
		m.initial_velocity_min = 0.5
		m.initial_velocity_max = 0.8
		m.gravity = Vector3(0.12, 0.05, 0.0)
		var c: Curve = Curve.new()
		c.max_value = 3.0
		c.add_point(Vector2(0, 0.7))
		c.add_point(Vector2(1, 2.8))
		var ct: CurveTexture = CurveTexture.new()
		ct.curve = c
		m.scale_curve = ct
		add_child(p)
	# falling leaves
	var leaves: GPUParticles3D = _specks(170, 9.0, 0.075, Color(0.72, 0.33, 0.1, 1.0))
	leaves.position = Vector3(26.0, 9.0, 30.0)
	var lm: ParticleProcessMaterial = leaves.process_material
	lm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	lm.emission_box_extents = Vector3(30.0, 2.0, 30.0)
	lm.direction = Vector3(1, -0.5, 0.2)
	lm.initial_velocity_min = 0.3
	lm.initial_velocity_max = 0.9
	lm.gravity = Vector3(0.05, -0.18, 0.0)
	lm.turbulence_enabled = true
	lm.turbulence_noise_strength = 0.6
	lm.turbulence_influence_min = 0.03
	lm.turbulence_influence_max = 0.1
	leaves.visibility_aabb = AABB(Vector3(-40, -14, -40), Vector3(80, 20, 80))
	leaves.preprocess = 8.0
	add_child(leaves)
	fireflies = _specks(110, 6.0, 0.05, Color(2.6, 2.1, 0.8, 1.0))
	fireflies.position = Vector3(26.0, 0.9, 30.0)
	var fm: ParticleProcessMaterial = fireflies.process_material
	fm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fm.emission_box_extents = Vector3(26.0, 0.7, 28.0)
	fm.initial_velocity_min = 0.1
	fm.initial_velocity_max = 0.35
	fm.gravity = Vector3.ZERO
	fm.spread = 180.0
	fireflies.visibility_aabb = AABB(Vector3(-30, -3, -32), Vector3(60, 6, 64))
	fireflies.preprocess = 5.0
	add_child(fireflies)


func _specks(n: int, life: float, size: float, col: Color) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m: ParticleProcessMaterial = ParticleProcessMaterial.new()
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(col, 0.0))
	g.set_color(1, Color(col, 0.0))
	g.add_point(0.15, col)
	g.add_point(0.75, col)
	var gt: GradientTexture1D = GradientTexture1D.new()
	gt.gradient = g
	gt.use_hdr = true
	m.color_ramp = gt
	p.process_material = m
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(size, size)
	var sm: StandardMaterial3D = StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.vertex_color_use_as_albedo = true
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = sm
	p.draw_pass_1 = q
	return p


func _lights() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.95
	env.ssao_radius = 0.9
	env.ssao_intensity = 2.2
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 48.0
	env.fog_depth_end = 105.0
	env.fog_depth_curve = 1.4
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 64.0
	sun.shadow_blur = 0.6
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 0.8
	sun.light_angular_distance = 0.0
	add_child(sun)
	altar_light = _lamp(Vector3(sc["altar"][0] / 16.0, 3.3, (sc["altar"][1] - 14.0) / map.a / 16.0), 14.0, Color(1.0, 0.82, 0.55))
	altar_light.shadow_enabled = true
	altar_light.shadow_blur = 1.4
	altar_light.shadow_caster_mask = 1
	near_light = _lamp(Vector3.ZERO, 5.0, Color(1.0, 0.85, 0.66))
	for q: Array in sc["lamps"]:
		var l: OmniLight3D = _lamp(Vector3(q[0] / 16.0, q[2] / 16.0, q[1] / map.a / 16.0), 5.6, Color(1.0, 0.72, 0.4))
		warm.append(l)
	for q: Array in sc["glows"]:
		var l: OmniLight3D = _lamp(Vector3(q[0] / 16.0, q[2] / 16.0, q[1] / map.a / 16.0 + 0.35), q[3] / 16.0 * 1.6 + 0.6, Color(1.0, 0.62, 0.32))
		warm.append(l)
	for q: Array in sc["flames"]:
		var f: MeshInstance3D = solid("flame")
		f.position = Vector3(q[0] / 16.0, q[2] / 16.0, q[1] / map.a / 16.0)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flames.append(f)


func _lamp(at: Vector3, r: float, c: Color) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.position = at
	l.omni_range = r
	l.omni_attenuation = 1.1
	l.light_color = c
	add_child(l)
	return l


## 0 day, 0.5 dusk, 1 night.
func set_night(v: float) -> void:
	night = v
	var day: Color = Color(1.0, 0.93, 0.8)
	var dusk: Color = Color(1.0, 0.7, 0.46)
	var moon: Color = Color(0.5, 0.6, 1.0)
	var k: float = minf(v * 2.0, 1.0)
	var m: float = maxf(v * 2.0 - 1.0, 0.0)
	sun.light_color = day.lerp(dusk, k).lerp(moon, m)
	sun.light_energy = lerpf(lerpf(1.62, 1.15, k), 0.26, m)
	var from: Vector3 = Vector3(-0.62, 0.8, 0.42).lerp(Vector3(-0.95, 0.42, 0.3), k).lerp(Vector3(0.5, 0.85, 0.45), m).normalized()
	sun.look_at_from_position(from * 40.0, Vector3.ZERO)
	env.ambient_light_color = Color(0.66, 0.66, 0.82).lerp(Color(0.62, 0.52, 0.72), k).lerp(Color(0.24, 0.27, 0.5), m)
	env.ambient_light_energy = lerpf(lerpf(0.86, 0.75, k), 0.85, m)
	var far: Color = Color(0.93, 0.8, 0.6).lerp(Color(0.85, 0.48, 0.36), k).lerp(Color(0.05, 0.05, 0.12), m)
	env.background_color = far
	env.fog_light_color = far
	env.fog_density = 0.75
	RenderingServer.global_shader_parameter_set(&"shine", lerpf(0.35, 1.9, v))
	altar_light.light_energy = lerpf(0.25, 4.2, v)
	for l: OmniLight3D in warm:
		l.visible = v > 0.12
		l.light_energy = lerpf(0.0, 2.0, v)
	fireflies.visible = v > 0.55
	near_light.visible = v > 0.3
	near_light.light_energy = maxf(v - 0.3, 0.0) * 1.1


func step(delta: float) -> void:
	sails.rotate(_spin, delta * 0.5)
	var t: float = Time.get_ticks_msec() / 1000.0
	for i: int in flames.size():
		var s: float = 1.0 + 0.16 * sin(t * 9.0 + i * 2.3) + 0.08 * sin(t * 23.0 + i)
		flames[i].scale = Vector3(1.0, s, 1.0)
	altar_light.light_energy = lerpf(0.25, 4.2, night) * (1.0 + 0.05 * sin(t * 7.0) + 0.03 * sin(t * 17.0))
