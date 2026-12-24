class_name View3D
extends Node3D
## R96 (view only, game-concept §10 "HD-2D"): the game drawn in 3D. The rules, the saves and the wire stay as they are, in flat world px; this node
## looks at the same scene and draws it again with a camera, a sun and shadows:
##   Ground3D   where a flat point lies in 3D, and back (the mouse)
##   Flat3D     what lies on the ground, as the flat game draws it, laid on the 3D floor
##   Solids3D   the houses, trees and the altar as meshes
##   Cards3D    whoever stands there, as upright pictures
## --hd2d turns it on; F10 goes between it and the flat game at any time (nothing of the game changes). So far only the surface: in a dungeon the
## flat game shows. Off, none of this exists.

const FOV: float = 26.0
const PITCH_DEG: float = 38.3
## PROVISIONAL (the trial the user approved, prototypes/hd2d-spike on feat/hd2d-spike): the lights and the air by the hour.
const LOOK_UP_PX: float = 8.0
const LAMP_UP_PX: float = 14.0
const LAMP_GAIN: float = 2.6
const ZONE_GAIN: float = 0.62
const POND_AT: Vector2 = Vector2(740.8, 502.4)
const POND_SIZE: Vector2 = Vector2(13.0, 13.5)
const EDGE_WOOD: int = 260

## --hd2d or F10.
static var wanted: bool = false
## The one that draws now (null: the flat game shows).
static var live: View3D = null
static var _floor_key: Array = []
static var _floor_kept: Array[ArrayMesh] = []

var main: Main
var world: GameWorld
var ground: Ground3D
var flat: Flat3D
var solids: Solids3D
var cards: Cards3D
var walls: Walls3D
var _data: WorldData
var cam: Camera3D
var env: Environment
var sun: DirectionalLight3D
var altar_lamp: OmniLight3D
var near_lamp: OmniLight3D  # a faint one the player carries, so that he is never lost in the dark
var lens: ColorRect
var _lens_layer: CanvasLayer
var _over: MeshInstance3D
var _floor_mat: ShaderMaterial
var _lamps: Dictionary[int, OmniLight3D] = {}  # by the flat light's instance id: it may be freed first
var _smoke: Dictionary[Node2D, GPUParticles3D] = {}
var _leaves: GPUParticles3D
var _flies: GPUParticles3D
var _off: Vector2 = Vector2.INF  # from the player to the camera's middle, smoothed (the flat camera goes by whole px)
var _hour: float = -1.0
var _layers: Dictionary[int, bool] = {}  # by instance id: one may be freed first
var _marks: Array[MeshInstance3D] = []  # the altar's lamps while a prayer shows them other than lit
var _was_scale: Window.ContentScaleMode = Window.CONTENT_SCALE_MODE_VIEWPORT


func _init(p_main: Main) -> void:
	name = &"View3D"
	main = p_main
	process_priority = 10  # after the players, the camera and SolidStage


func _exit_tree() -> void:
	_stop()


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_F10:
		wanted = not wanted
		get_viewport().set_input_as_handled()
	elif live == self and event.is_action_pressed(&"toggle_evening"):  # Lighting is hidden here and does not hear it
		world.lighting.set_evening(not world.lighting.evening_on)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var on: bool = wanted and main.world != null and main.world.data != null and main.current_map == Config.MAP_SURFACE and ArtStyle.fable \
		and main.player != null and is_instance_valid(main.player)
	if on and live != null and world != null and flat != null and (world != main.world or _data != main.world.data or solids.stage != world.solids):
		_stop()  # another world was loaded
	if on != (live == self):
		if on:
			_start()
		else:
			_stop()
	if live == self:
		_follow(delta)


# --- on and off --------------------------------------------------------------------------------------------------------------------------

func _start() -> void:
	live = self
	world = main.world
	_data = world.data
	ground = Ground3D.new()
	var oak: bool = Village.kind_of(world.data) == Village.Kind.OAK
	if oak:
		Solids3D.heights_into(ground, Vector2(Village.origin_of(world.data) * Config.TILE))
	flat = Flat3D.new()
	add_child(flat)
	flat.look_at_canvas(get_viewport().world_2d)
	solids = Solids3D.new()
	add_child(solids)
	solids.setup(world.solids, ground)
	solids.follow(0.0)
	walls = Walls3D.new()
	add_child(walls)
	walls.setup(world.builds, ground)
	cards = Cards3D.new()
	add_child(cards)
	cards.setup(world.entities, ground, solids)
	_build_floor(oak)
	_build_wood()
	_build_lights()
	_build_air()
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 4.0
	cam.far = 160.0
	add_child(cam)
	cam.make_current()
	_lens_layer = CanvasLayer.new()
	_lens_layer.layer = -1  # over the 3D picture, under the HUD
	add_child(_lens_layer)
	lens = ColorRect.new()
	lens.set_anchors_preset(Control.PRESET_FULL_RECT)
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lm: ShaderMaterial = ShaderMaterial.new()
	lm.shader = load("res://view3d/lens.gdshader") as Shader
	lens.material = lm
	_lens_layer.add_child(lens)
	var win: Window = get_window()
	_was_scale = win.content_scale_mode
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS  # the 3D picture at the window's own size, the HUD as before
	get_viewport().canvas_cull_mask &= ~(Flat3D.WORLD | Flat3D.ABOVE)
	world.lighting.visible = false
	world.solids.set_process(false)
	_off = Vector2.INF
	_hour = -1.0


func _stop() -> void:
	if live != self:
		return
	live = null
	cards.leave()
	walls.leave()
	for id: int in _layers:
		var item: CanvasItem = instance_from_id(id) as CanvasItem
		if item != null:
			item.visibility_layer = 1
	_layers.clear()
	if is_instance_valid(world):
		world.lighting.visible = true
		world.solids.set_process(world.solids.is_visible_in_tree())
	if is_inside_tree():
		get_window().content_scale_mode = _was_scale
		get_viewport().canvas_cull_mask |= Flat3D.WORLD | Flat3D.ABOVE
	RenderingServer.global_shader_parameter_set(&"hero", Vector3(0, -1000, 0))
	_lamps.clear()
	_smoke.clear()
	_marks.clear()
	for n: Node in get_children():
		n.queue_free()
	flat = null
	solids = null
	cards = null
	walls = null


## Which picture each part of the world is in: what lies under the entities, what lies over them, or neither (it is 3D, or light).
func _sort_layers() -> void:
	_put(world, Flat3D.WORLD)
	var line: int = world.entities.get_index()
	for n: Node in world.get_children():
		var c: CanvasItem = n as CanvasItem
		if c == null:
			continue
		var layer: int = Flat3D.UNDER if c.get_index() < line else Flat3D.ABOVE
		if c == world.entities or c == world.solids or c == world.lighting or c == world.leaves or c == world.village.flats:
			layer = Flat3D.NOWHERE
		_put(c, layer)
	_put(world.builds.walls_part(), Flat3D.NOWHERE)
	for n: Node in main.get_children():
		if n is Feel:
			_put(n as Feel, Flat3D.ABOVE)


func _put(c: CanvasItem, layer: int) -> void:
	if c.visibility_layer != layer:
		c.visibility_layer = layer
		_layers[c.get_instance_id()] = true


# --- what is built once ------------------------------------------------------------------------------------------------------------------

func _build_floor(oak: bool) -> void:
	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = load("res://view3d/ground.gdshader") as Shader
	_floor_mat.set_shader_parameter(&"flat_view", flat.under.get_texture())
	_floor_mat.set_shader_parameter(&"meadow", load(TilesetBuilder.MACRO_PATH) as Texture2D)
	_floor_mat.set_shader_parameter(&"flat_size", Vector2(Flat3D.SIZE))
	var map: Rect2i = Rect2i(world.map_rect_px())
	_floor_mat.set_shader_parameter(&"map_size", Vector2(map.size))
	var fine: Rect2i = Rect2i()
	if oak:
		var grown: int = ceili(Ground3D.FADE_PX / 32.0) * 32
		var at: Vector2i = Village.origin_of(world.data) * Config.TILE
		var from: Vector2i = Vector2i((Vector2(at) / 32.0).floor()) * 32 - Vector2i(grown, grown)
		var to: Vector2i = Vector2i((Vector2(at + Village.layout_of(world.data).size * Config.TILE) / 32.0).ceil()) * 32 + Vector2i(grown, grown)
		fine = Rect2i(from, to - from)
	for m: ArrayMesh in _floor_of(map.grow(1024), fine):
		_mesh(m)
	if oak:
		var pond: MeshInstance3D = MeshInstance3D.new()
		var q: PlaneMesh = PlaneMesh.new()
		q.size = POND_SIZE
		pond.mesh = q
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load("res://view3d/water.gdshader") as Shader
		pond.material_override = m
		var p: Vector2 = Vector2(Village.origin_of(world.data) * Config.TILE) + POND_AT
		pond.position = Vector3(p.x * Ground3D.PX, -0.13, p.y / Ground3D.A * Ground3D.PX)
		pond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pond)
	_over = MeshInstance3D.new()
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2(Flat3D.SIZE.x, Flat3D.SIZE.y / Ground3D.A) * Ground3D.PX
	_over.mesh = sheet
	var om: ShaderMaterial = ShaderMaterial.new()
	om.shader = load("res://view3d/over.gdshader") as Shader
	om.set_shader_parameter(&"view", flat.above.get_texture())
	om.render_priority = 20
	_over.material_override = om
	_over.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_over)


## The floor's meshes, kept for the next time the view starts (they take a while, and only a new world changes them). In squares, as the Mobile
## renderer gives a mesh the light of eight lamps at most.
func _floor_of(all: Rect2i, fine: Rect2i) -> Array[ArrayMesh]:
	var key: Array = [all, fine, ground.origin]
	if key != _floor_key:
		_floor_key = key
		_floor_kept.clear()
		for part: Array in [[all, 32, fine, 512], [fine, 4, Rect2i(), 256]]:
			var r: Rect2i = part[0]
			var d: int = part[1]
			var hole: Rect2i = part[2]
			var side: int = part[3]
			for y: int in range(r.position.y, r.end.y, side):
				for x: int in range(r.position.x, r.end.x, side):
					var m: ArrayMesh = ground.floor_mesh(Rect2i(x, y, side, side).intersection(r), d, hole)
					if m != null and m.get_surface_count() > 0:
						_floor_kept.append(m)
	return _floor_kept


func _mesh(m: ArrayMesh) -> void:
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = m
	n.material_override = _floor_mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


## Trees past the map's edge, where the camera sees over it: only a picture, nobody gets there.
func _build_wood() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = world.data.world_seed
	var map: Rect2 = world.map_rect_px()
	for i: int in EDGE_WOOD:
		var out: float = 12.0 + rng.randf() * rng.randf() * 330.0
		var p: Vector2 = Vector2(rng.randf_range(map.position.x - 300.0, map.end.x + 300.0), map.position.y - out)
		if i % 5 == 1:
			p = Vector2(map.position.x - out, rng.randf_range(map.position.y, map.end.y))
		elif i % 5 == 2:
			p = Vector2(map.end.x + out, rng.randf_range(map.position.y, map.end.y))
		var n: MeshInstance3D = MeshInstance3D.new()
		n.mesh = Solids3D.mesh(StringName("tree_%d" % rng.randi_range(0, 9)))
		n.position = ground.at(p)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)


func _build_lights() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.95
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 2.2
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_curve = 1.4
	env.fog_density = 0.75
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
	altar_lamp = _omni(14.0, Color(1.0, 0.82, 0.55))
	altar_lamp.shadow_enabled = true
	altar_lamp.shadow_blur = 1.4
	altar_lamp.shadow_caster_mask = 1  # not the altar's own (Solids3D puts it on layer 2)
	near_lamp = _omni(5.0, Color(1.0, 0.85, 0.66))


func _omni(reach: float, c: Color) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.light_color = c
	add_child(l)
	return l


func _build_air() -> void:
	_leaves = _specks(170, 9.0, 0.075, Color(0.72, 0.33, 0.1, 1.0))
	var lm: ParticleProcessMaterial = _leaves.process_material as ParticleProcessMaterial
	lm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	lm.emission_box_extents = Vector3(30.0, 2.0, 30.0)
	lm.direction = Vector3(1, -0.5, 0.2)
	lm.initial_velocity_min = 0.3
	lm.initial_velocity_max = 0.9
	lm.gravity = Vector3(0.05, -0.18, 0.0)
	_leaves.visibility_aabb = AABB(Vector3(-40, -14, -40), Vector3(80, 20, 80))
	_leaves.preprocess = 8.0
	add_child(_leaves)
	_flies = _specks(110, 6.0, 0.05, Color(2.6, 2.1, 0.8, 1.0))
	var fm: ParticleProcessMaterial = _flies.process_material as ParticleProcessMaterial
	fm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fm.emission_box_extents = Vector3(26.0, 0.7, 28.0)
	fm.initial_velocity_min = 0.1
	fm.initial_velocity_max = 0.35
	fm.gravity = Vector3.ZERO
	fm.spread = 180.0
	_flies.visibility_aabb = AABB(Vector3(-30, -3, -32), Vector3(60, 6, 64))
	_flies.preprocess = 5.0
	add_child(_flies)


func _specks(n: int, life: float, size: float, col: Color) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.local_coords = false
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


func _chimney() -> GPUParticles3D:
	var p: GPUParticles3D = _specks(26, 5.5, 0.34, Color(0.86, 0.8, 0.76, 0.42))
	var m: ParticleProcessMaterial = p.process_material as ParticleProcessMaterial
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
	p.preprocess = 4.0
	return p


# --- every frame -------------------------------------------------------------------------------------------------------------------------

func _follow(delta: float) -> void:
	_sort_layers()
	var p: Player = main.player
	var hero: Vector2 = p.position
	if p.smooth_draw and p.tick_from.distance_to(p.sim_position) <= Player.MAX_DRAWN_STEP_PX:
		hero = p.tick_from.lerp(p.sim_position, clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0))
	var shake: Vector2 = PlayerCamera.shake_now()
	var off: Vector2 = main.camera.global_position - shake - p.position
	_off = off if _off == Vector2.INF or _off.distance_to(off) > 160.0 else _off.lerp(off, 1.0 - exp(-delta * 22.0))
	var middle: Vector2 = hero + _off
	var view_px: Vector2 = main.camera.get_viewport_rect().size / main.camera.zoom
	if flat.fit(view_px):
		_floor_mat.set_shader_parameter(&"flat_size", Vector2(flat.size))
		(_over.mesh as PlaneMesh).size = Vector2(flat.size.x, flat.size.y / Ground3D.A) * Ground3D.PX
		cards.near = Rect2(Cards3D.NEAR.position * flat.scale, Cards3D.NEAR.size * flat.scale)
	flat.follow(middle)
	solids.follow(delta)
	walls.follow()
	cards.hero = p
	cards.hero_at = hero
	cards.floor_at = ground.height(hero)
	cards.follow(middle)
	_floor_mat.set_shader_parameter(&"flat_at", flat.corner)
	_over.position = ground.at(flat.corner + Vector2(flat.size) / 2.0) * Vector3(1, 0, 1) + Vector3(0, ground.height(hero), 0)
	# the camera: as far off as makes a px at the middle as big as the flat game's
	var dist: float = view_px.y * Ground3D.PX / 2.0 / tan(deg_to_rad(FOV / 2.0))
	var look: Vector3 = ground.at(middle) * Vector3(1, 0, 1) + Vector3(0, ground.height(hero) + LOOK_UP_PX * Ground3D.PX, 0)
	cam.position = look + Vector3(0, sin(deg_to_rad(PITCH_DEG)), cos(deg_to_rad(PITCH_DEG))) * dist
	cam.rotation = Vector3(-deg_to_rad(PITCH_DEG), 0, 0)
	cam.h_offset = shake.x * Ground3D.PX
	cam.v_offset = -shake.y * Ground3D.PX
	env.fog_depth_begin = dist + 14.0
	env.fog_depth_end = dist + 75.0
	var at: Vector3 = ground.at(hero, 10.0)
	RenderingServer.global_shader_parameter_set(&"hero", at)
	near_lamp.position = at + Vector3(0, 0.6, 0.6)
	_leaves.position = look * Vector3(1, 0, 1) + Vector3(0, 9.0, 0)
	_flies.position = look * Vector3(1, 0, 1) + Vector3(0, 0.9, 0)
	_light(delta)
	_mark_lamps()


## The hour and every lamp as the flat game's Lighting has them.
func _light(_delta: float) -> void:
	var l: Lighting = world.lighting
	var hour: float = 0.0
	if l.evening_on:
		hour = l.daylight_shown if l.daylight_shown >= 0.0 else 0.5
	if hour != _hour:
		_hour = hour
		_set_hour(hour)
	var t: float = Time.get_ticks_msec() / 1000.0
	var zone: SafeZone = l.altar_light.zone
	var lit: bool = zone != null and l.altar_light.is_lit()
	altar_lamp.visible = lit
	if lit:
		altar_lamp.position = ground.at(zone.center, 0.0) + Vector3(0, 3.3, 0.4)
		altar_lamp.light_energy = lerpf(0.25, 3.2, hour) * (1.0 + 0.05 * sin(t * 7.0) + 0.03 * sin(t * 17.0))
		RenderingServer.global_shader_parameter_set(&"zone", Vector4(zone.center.x, zone.center.y, zone.radius * l.altar_light.ground_light.texture_scale,
			l.altar_light.ground_light.energy * ZONE_GAIN * lerpf(0.35, 1.0, hour)))
	else:
		RenderingServer.global_shader_parameter_set(&"zone", Vector4.ZERO)
	var seen: Dictionary[int, bool] = {}
	for n: Node in l.torches.get_children():
		var flat_lamp: PointLight2D = n as PointLight2D
		if flat_lamp == null:
			continue
		seen[flat_lamp.get_instance_id()] = true
		if solids.lifts.has(flat_lamp):
			_lamp(flat_lamp, solids.lifts[flat_lamp])
		else:
			_lamp(flat_lamp, ground.at(flat_lamp.position + Vector2(0, LAMP_UP_PX), LAMP_UP_PX))
	var carried: Dictionary[PointLight2D, Cards3D.Card] = cards.lights()
	for flat_lamp: PointLight2D in carried:
		seen[flat_lamp.get_instance_id()] = true
		var holder: Node2D = carried[flat_lamp].node
		var off: Vector2 = flat_lamp.global_position - holder.global_position
		_lamp(flat_lamp, ground.at(holder.position, maxf(-off.y, LAMP_UP_PX) / cos(Cards3D.PITCH)) + Vector3(off.x * Ground3D.PX, 0.0, 0.5))
	for id: int in _lamps.keys():
		if not seen.has(id):
			_lamps[id].queue_free()
			_lamps.erase(id)
	for v: Variant in solids.lifts.keys():
		if is_instance_valid(v) and v is VillageSmoke:
			var n: Node2D = v
			if not _smoke.has(n):
				_smoke[n] = _chimney()
				_smoke[n].position = solids.lifts[n]
				add_child(_smoke[n])
			_smoke[n].visible = n.is_visible_in_tree()
			var puff: StandardMaterial3D = (_smoke[n].draw_pass_1 as QuadMesh).material as StandardMaterial3D
			puff.albedo_color = Color.WHITE.lerp(Color(0.34, 0.33, 0.44), _hour)


## What the altar's own drawing shows of a lamp that is not lit during a prayer (Altar.Look): an ember, soot, a guttering flame.
func _mark_lamps() -> void:
	var a: Altar = world.altar
	var n: int = a.looks.size() if a != null and a.seen != null else 0
	for i: int in n:
		if i >= _marks.size():
			var q: QuadMesh = QuadMesh.new()
			q.size = Vector2(2.4, 3.0) * Ground3D.PX
			var sm: StandardMaterial3D = StandardMaterial3D.new()
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			q.material = sm
			var made: MeshInstance3D = MeshInstance3D.new()
			made.mesh = q
			made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(made)
			_marks.append(made)
		var look: int = a.looks[i]
		_marks[i].visible = look == Altar.Look.EMBER or look == Altar.Look.SOOT or look == Altar.Look.GUTTER
		if _marks[i].visible:
			var p: Vector3 = a.lamp_at(i)
			_marks[i].position = ground.at(a.position, p.z + 1.5) + Vector3(p.x, 0.0, p.y / Ground3D.A) * Ground3D.PX
			((_marks[i].mesh as QuadMesh).material as StandardMaterial3D).albedo_color = Altar.EMBER if look == Altar.Look.EMBER \
				else (Altar.SOOT if look == Altar.Look.SOOT else Altar.GUTTER_TIP)
	for i: int in range(n, _marks.size()):
		_marks[i].visible = false


func _lamp(from: PointLight2D, at: Vector3) -> void:
	var id: int = from.get_instance_id()
	if not _lamps.has(id):
		_lamps[id] = _omni(1.0, Color(1.0, 0.72, 0.4))
	var l: OmniLight3D = _lamps[id]
	l.visible = from.enabled and from.energy > 0.01
	if not l.visible:
		return
	l.position = at
	l.omni_range = from.texture.get_width() * from.texture_scale / 2.0 * Ground3D.PX * 1.4
	l.light_energy = from.energy * LAMP_GAIN * minf(_hour * 2.0, 1.0)


## 0 day, 0.5 the dusk, 1 night (DayClock.darkness).
func _set_hour(v: float) -> void:
	var k: float = minf(v * 2.0, 1.0)
	var m: float = maxf(v * 2.0 - 1.0, 0.0)
	sun.light_color = Color(1.0, 0.93, 0.8).lerp(Color(1.0, 0.7, 0.46), k).lerp(Color(0.5, 0.6, 1.0), m)
	sun.light_energy = lerpf(lerpf(1.62, 1.15, k), 0.26, m)
	var from: Vector3 = Vector3(-0.62, 0.8, 0.42).lerp(Vector3(-0.95, 0.42, 0.3), k).lerp(Vector3(0.5, 0.85, 0.45), m).normalized()
	sun.look_at_from_position(from * 40.0, Vector3.ZERO)
	env.ambient_light_color = Color(0.66, 0.66, 0.82).lerp(Color(0.62, 0.52, 0.72), k).lerp(Color(0.24, 0.27, 0.5), m)
	env.ambient_light_energy = lerpf(lerpf(0.86, 0.75, k), 0.85, m)
	var far: Color = Color(0.93, 0.8, 0.6).lerp(Color(0.85, 0.48, 0.36), k).lerp(Color(0.05, 0.05, 0.12), m)
	env.background_color = far
	env.fog_light_color = far
	RenderingServer.global_shader_parameter_set(&"shine", lerpf(0.35, 1.9, v))
	_flies.visible = v > 0.55
	near_lamp.visible = v > 0.3
	near_lamp.light_energy = maxf(v - 0.3, 0.0) * 1.1


# --- the mouse ---------------------------------------------------------------------------------------------------------------------------

## The world px on the ground under the mouse (INF: none, the sky).
func mouse_px() -> Vector2:
	return ground_under(get_viewport().get_mouse_position())


func ground_under(screen: Vector2) -> Vector2:
	if cam == null or not cam.is_inside_tree():
		return Vector2.INF
	var shake: Vector3 = cam.basis.x * cam.h_offset + cam.basis.y * cam.v_offset  # 2-1a: the camera's shake never moves the aim
	return ground.hit(cam.project_ray_origin(screen) - shake, cam.project_ray_normal(screen))


## What of the world the picture shows (px), about: as wide as at its middle.
func seen_px() -> Rect2:
	var s: Vector2 = get_viewport().get_visible_rect().size
	var left: Vector2 = ground_under(Vector2(0.0, s.y / 2.0))
	var top: Vector2 = ground_under(Vector2(s.x / 2.0, 0.0))
	var low: Vector2 = ground_under(Vector2(s.x / 2.0, s.y))
	if left == Vector2.INF or top == Vector2.INF or low == Vector2.INF:
		return Rect2(flat.corner, Vector2(flat.size))
	return Rect2(left.x, top.y, (top.x - left.x) * 2.0, low.y - top.y)
