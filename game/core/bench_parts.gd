class_name BenchParts
extends RefCounted
## --bench-parts: after the bench's window, what the 3D picture's GPU time goes into on this machine: each part off for a while against the whole picture before and
## after it. The world stands still and no frame waits for the screen, so that the graphics card runs at its full clock (one that idles slows down, and its
## times then say nothing).

const WAIT: int = 14
const TAKE: int = 36
## Frames before the first: the card comes up to its clock.
const WARM: int = 150

const FLOOR_LINES: String = """float line = max(max(textureLod(signs, at + vec2(one.x, 0.0), 0.0).a, textureLod(signs, at - vec2(one.x, 0.0), 0.0).a),
			max(textureLod(signs, at + vec2(0.0, one.y), 0.0).a, textureLod(signs, at - vec2(0.0, one.y), 0.0).a));"""

var v: View3D
var lines: PackedStringArray = []
var _tree: SceneTree
var _vp: RID


func run(main: Main) -> PackedStringArray:
	v = View3D.live
	if v == null:
		return lines
	_tree = main.get_tree()
	var root: Window = _tree.root
	_vp = root.get_viewport_rid()
	View3D.held = true
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	main.set_physics_process(false)
	var flats: Array[SubViewport] = [v.flat.under, v.flat.above, v.flat.signs]
	for s: SubViewport in flats:
		RenderingServer.viewport_set_measure_render_time(s.get_viewport_rid(), true)
	for i: int in WARM:
		await _tree.process_frame
	var scale: float = root.scaling_3d_scale
	var town: BenchTown = BenchTown.new(v, self) if v.town != null else null
	var parts: Dictionary[String, Callable] = town.rows() if town != null else _rows(root, scale)
	var whole: Vector2 = await _measure()
	lines.append("parts     whole %.2f ms (a frame %.2f ms), scale %.2f, %d draw calls, flat pictures %.2f %.2f %.2f ms" % [whole.x, whole.y, scale,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), _gpu(flats[0].get_viewport_rid()),
		_gpu(flats[1].get_viewport_rid()), _gpu(flats[2].get_viewport_rid())])
	var all: Vector2i = triangles(_vp)
	lines.append("          %d thousand triangles seen, %d thousand into the shadows" % [all.x / 1000, all.y / 1000])
	for part: String in parts:
		parts[part].call(false)
		if part.begins_with("~"):
			await _tree.create_timer(0.4, true, false, true).timeout  # a new shader is compiled first
		var off: Vector2 = await _measure()
		var less: Vector2i = triangles(_vp)
		parts[part].call(true)
		var after: Vector2 = await _measure()
		var saves: Vector2 = (whole + after) / 2.0 - off
		lines.append("part      %-24s %6.2f ms (%5.1f%%)   a frame %6.2f ms   thousand triangles %5d, into the shadows %5d" % [part, saves.x,
			100.0 * saves.x / maxf(whole.x, 0.001), saves.y, (all.x - less.x) / 1000, (all.y - less.y) / 1000])
		whole = after
	View3D.held = false
	return lines


## What the picture of every other map is made of.
func _rows(root: Window, scale: float) -> Dictionary[String, Callable]:
	var parts: Dictionary[String, Callable] = {
		"nothing": func(_on: bool) -> void: pass,
		"decor (grass, flowers)": func(on: bool) -> void: if v.decor != null: v.decor.visible = on,
		"cards (people, plants)": func(on: bool) -> void: v.cards.visible = on,
		"solids (houses, trees)": func(on: bool) -> void: v.solids.visible = on,
		"walls": func(on: bool) -> void: v.walls.visible = on,
		"leaves and flies": func(on: bool) -> void: _air(on),
		"rain or fog": func(on: bool) -> void: if v.weather != null: v.weather.visible = on,
		"lamps": func(on: bool) -> void: _lamps(on),
	}
	if not MapCam.now.dotted:  # its size goes by its dots, frame by frame
		parts["scale x0.8"] = func(on: bool) -> void: root.scaling_3d_scale = scale if on else scale * 0.8
	if not View3D.cheap():
		if v.env.ssao_enabled:
			parts["corner shade (ssao)"] = func(on: bool) -> void: v.env.ssao_enabled = on
		parts["glow"] = func(on: bool) -> void: v.env.glow_enabled = on
		if v.delve != null:  # a wide dungeon's is the engine's own
			if v.cam.attributes != null:
				var soft: CameraAttributes = v.cam.attributes
				parts["blur"] = func(on: bool) -> void: v.cam.attributes = soft if on else null
			return parts
		parts["blur"] = func(on: bool) -> void: v.lens.visible = on
		var lens: ShaderMaterial = v.lens.soft
		parts["~blur, all of it copied"] = func(on: bool) -> void: v.lens.copy_all(not on)
		parts["~blur, only the copy"] = func(on: bool) -> void: _other(lens, "i < 9", "i < 0", on)
		parts["~blur, 5 not 9 reads"] = func(on: bool) -> void: _other(lens, "i < 9", "i < 5", on)
		parts["~blur, no small copies"] = func(on: bool) -> void: _other(lens, "filter_linear_mipmap", "filter_linear", on)
		if v.altar_lamp.shadow_enabled:
			parts["altar shadow"] = func(on: bool) -> void: v.altar_lamp.shadow_enabled = on
	# not off but drawn another way ("on" is as the game has it)
	parts["~decor lit by corners"] = func(on: bool) -> void: _other(Decor3D._mat, "render_mode ", "render_mode vertex_lighting, ", on)
	parts["~decor half as much"] = func(on: bool) -> void: _half(on)
	parts["~floor, no dark lines"] = func(on: bool) -> void: _other(v._floor_mat, FLOOR_LINES, "float line = 0.0;", on)
	parts["sun shadow"] = func(on: bool) -> void: v.sun.shadow_enabled = on
	return parts


## The middle of some frames: the 3D picture's GPU time and the time from frame to frame (ms).
func _measure() -> Vector2:
	for i: int in WAIT:
		await _tree.process_frame
	var gpu: PackedFloat64Array = []
	var frame: PackedFloat64Array = []
	var was: int = Time.get_ticks_usec()
	for i: int in TAKE:
		await _tree.process_frame
		var now: int = Time.get_ticks_usec()
		frame.append((now - was) / 1000.0)
		was = now
		gpu.append(_gpu(_vp))
	gpu.sort()
	frame.sort()
	return Vector2(gpu[TAKE / 2], frame[TAKE / 2])


## Material `m` with its shader's first `from` as `to`, or as it was.
var _was: Dictionary[ShaderMaterial, Shader] = {}


func _other(m: ShaderMaterial, from: String, to: String, on: bool) -> void:
	if m == null:
		return
	if on:
		m.shader = _was[m]
		return
	_was[m] = m.shader
	var s: Shader = Shader.new()
	s.code = m.shader.code.replace(from, to).replace("#include \"res:", "#include  \"res:").replace("#include \"", "#include \"%s/" % m.shader.resource_path.get_base_dir())  # a shader without a file has no folder
	m.shader = s


func _half(on: bool) -> void:
	if v.decor != null:
		for one: MultiMeshInstance3D in v.decor._all.values():
			one.multimesh.visible_instance_count = -1 if on else one.multimesh.instance_count / 2


## What `viewport`'s 3D picture drew in the last frame: seen, and into the shadows (a card that is quick with px may be slow with these).
static func triangles(viewport: RID) -> Vector2i:
	return Vector2i(RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))


static func _gpu(viewport: RID) -> float:
	return RenderingServer.viewport_get_measured_render_time_gpu(viewport)


var _flew: Array[GPUParticles3D] = []


func _air(on: bool) -> void:
	if not on:
		_flew = ([v._leaves, v._flies] as Array[GPUParticles3D]).filter(func(p: GPUParticles3D) -> bool: return p != null and p.visible)
	for p: GPUParticles3D in _flew:
		p.visible = on


func _lamps(on: bool) -> void:
	for l: OmniLight3D in v._lamps.values():
		l.light_cull_mask = 0xfffff if on else 0
