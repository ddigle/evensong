class_name Bench3D
extends Node
## Walks a fixed round through the village and times the frames, once with everything on and once for each thing turned off. Report: console and
## user://bench_<time>.txt (%APPDATA%\EvensongHD2D).

signal done(text: String)
const WARM: float = 3.0
## Village px the walker passes: past the altar, up to the inn, to the smithy, by the pond, back.
const ROUND: Array[Vector2] = [Vector2(424, 384), Vector2(250, 300), Vector2(520, 354), Vector2(600, 400), Vector2(620, 520), Vector2(424, 460)]
const PASSES: Array[Array] = [["낮, 모두 켬", 0.0, ""], ["밤, 모두 켬", 1.0, ""], ["밤, 흐림 끔", 1.0, "dof"], ["밤, 빛 번짐 끔", 1.0, "glow"], ["밤, 틈새 그늘 끔", 1.0, "ao"], ["밤, 그림자 끔", 1.0, "shadow"],
	["밤, 모두 끔", 1.0, "dof,glow,ao,shadow"], ["밤, 모두 켬, 해상도 절반", 1.0, "half"]]
var main: Node
var seconds: float
var _pass: int = -1
var _t: float = 0.0
var _next: int = 0
var _path: PackedVector2Array = PackedVector2Array()
var _ms: PackedFloat64Array = PackedFloat64Array()
var _gpu: PackedFloat64Array = PackedFloat64Array()
var _cpu: PackedFloat64Array = PackedFloat64Array()
var _calls: PackedFloat64Array = PackedFloat64Array()
var _tris: PackedFloat64Array = PackedFloat64Array()
var _last: int = 0
var _scale: float = 1.0  # the person's own choice, put back at the end
var _time: float = 0.0
var _on: Dictionary[String, bool] = {}
var _lines: PackedStringArray = PackedStringArray()


func _init(m: Node, s: int) -> void:
	main = m
	seconds = maxf(s, 1) / PASSES.size()
	_path = round_path(m.map)


func _ready() -> void:
	_scale = get_viewport().scaling_3d_scale
	_time = main.time_to
	_on = main.on.duplicate()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var vp: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var w: Window = get_window()
	_say("Evensong HD-2D bench, %s" % Time.get_datetime_string_from_system(false, true))
	_say("cpu %s, %d threads, %s" % [OS.get_processor_name(), OS.get_processor_count(), Engine.get_architecture_name()])
	_say("gpu %s, %s / %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name()])
	_say("window %dx%d, 3D scale %.2f, screen %.0f Hz, vsync off" % [w.size.x, w.size.y, get_viewport().scaling_3d_scale, DisplayServer.screen_get_refresh_rate()])
	_say("%-22s %7s %9s %9s %9s %9s %7s %9s" % ["", "fps", "ms med", "ms p95", "gpu med", "cpu med", "draws", "tris k"])
	_go(0)


func _say(s: String) -> void:
	_lines.append(s)
	print(s)


func at_pass() -> int:
	return _pass


func _go(n: int) -> void:
	_pass = n
	if (PASSES[n][2] as String) == "half":
		get_viewport().scaling_3d_scale = _scale * 0.5
	_t = 0.0
	_last = 0
	for a: PackedFloat64Array in [_ms, _gpu, _cpu, _calls, _tris]:
		a.clear()
	main.time_to = PASSES[n][1]
	main.stage.set_night(main.time_to)
	for k: String in ["dof", "glow", "shadow", "ao"]:
		main.on[k] = not (PASSES[n][2] as String).split(",").has(k)
	main._apply()


## The whole round as steps of 8 px that the hero's feet fit through.
static func round_path(map: GroundMap) -> PackedVector2Array:
	var g: AStarGrid2D = AStarGrid2D.new()
	g.region = Rect2i(0, 0, int(map.size.x) / 8, int(map.size.y) / 8)
	g.cell_size = Vector2(8, 8)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	for y: int in g.region.size.y:
		for x: int in g.region.size.x:
			g.set_point_solid(Vector2i(x, y), not map.can_stand(Vector2(x, y) * 8.0))
	var out: PackedVector2Array = PackedVector2Array()
	var at: Vector2i = Vector2i(ROUND[0] / 8.0)
	for i: int in ROUND.size():  # each leg from where the last one really ended (a target may be blocked)
		out.append_array(g.get_point_path(at, Vector2i(ROUND[(i + 1) % ROUND.size()] / 8.0), true))
		at = Vector2i(out[-1] / 8.0)
	return out


func way() -> Vector2:
	var d: Vector2 = _path[_next] - main.hero.at
	if d.length() < 5.0:
		_next = (_next + 1) % _path.size()
	return d.normalized()


func strikes() -> bool:
	return fmod(_t, 2.0) < 0.05


func _process(delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	_t += delta
	if _t > WARM and _last > 0:
		var vp: RID = get_viewport().get_viewport_rid()
		_ms.append((now - _last) / 1000.0)
		_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu())
		_calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_tris.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)
	_last = now
	if _t < WARM + seconds:
		return
	var sum: float = 0.0
	for v: float in _ms:
		sum += v
	_say("%-22s %7.1f %9.2f %9.2f %9.2f %9.2f %7.0f %9.0f" % [PASSES[_pass][0], _ms.size() / sum * 1000.0, _at(_ms, 0.5), _at(_ms, 0.95), _at(_gpu, 0.5), _at(_cpu, 0.5), _at(_calls, 0.5), _at(_tris, 0.5)])
	if _pass + 1 < PASSES.size():
		_go(_pass + 1)
		return
	var path: String = "user://bench_%s.txt" % Time.get_datetime_string_from_system().replace(":", "")
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_lines) + "\n")
	print("saved ", ProjectSettings.globalize_path(path))
	print("HD2D_BENCH done")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	get_viewport().scaling_3d_scale = _scale
	main.time_to = _time
	main.on = _on
	main._apply()
	done.emit("\n".join(_lines))
	set_process(false)


func _at(a: PackedFloat64Array, q: float) -> float:
	var b: PackedFloat64Array = a.duplicate()
	b.sort()
	return b[int((b.size() - 1) * q)] if not b.is_empty() else 0.0
