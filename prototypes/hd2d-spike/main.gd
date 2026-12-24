extends Node3D
## HD-2D trial: the oak village's square to walk, aim, fight and build in. Keys are on the screen (F1 hides them). README.md says what it is for.
##
## After `--`:  --shot=<png> --at=<x>,<y> --night=<0..1> --frames=<n> --yaw=<deg> --pitch=<deg> --zoom=<f> --hide=<0..2> --aim=<x>,<y> --clean
##              --off=dof,glow,shadow,ao  --scale=<0.5..1>  --bench[=seconds]  --selftest

const WALK: float = 72.0  # px/s, the game's Config.WALK_SPEED
const ARROW: float = 260.0
const FOV: float = 26.0
const VIEW_PX: float = 270.0  # what the game shows from top to bottom
const HIDES: PackedStringArray = ["그대로", "모습 비치기", "가리는 것 뚫기"]
const SCALES: Array[float] = [1.0, 0.75, 0.5]
const TIMES: PackedStringArray = ["낮", "해질녘", "밤"]


class Foe:
	var fig: Figure
	var home: Vector2
	var hp: int = 3
	var back: float = 0.0


class Shot:
	var node: MeshInstance3D
	var at: Vector2
	var dir: Vector2
	var left: float
	var up: float


var stage: Stage
var map: GroundMap
var cam: Camera3D
var lens: ColorRect
var hero: Figure
var foes: Array[Foe] = []
var folk: Array[Dictionary] = []
var shots: Array[Shot] = []
var walls: Dictionary[Vector2i, MeshInstance3D] = {}
var ring: MeshInstance3D
var beam: MeshInstance3D
var label: Label
var small: Label
var look: Vector3 = Vector3.ZERO
var pitch: float = 38.3
var yaw: float = 0.0
var zoom: float = 1.0
var bow: bool = false
var hide_mode: int = 2
var time_to: float = 0.0
var on: Dictionary[String, bool] = {"dof": true, "glow": true, "shadow": true, "ao": true}
var aim_at: Vector2 = Vector2.INF
var args: Dictionary[String, String] = {}
var bench: Bench3D
var report: String = ""  # the last measurement, shown until F1
var _struck: bool = false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	stage = Stage.new()
	add_child(stage)
	stage.build()
	map = stage.map
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 4.0
	cam.far = 220.0
	add_child(cam)
	var under: CanvasLayer = CanvasLayer.new()
	under.layer = 0
	add_child(under)
	lens = ColorRect.new()
	lens.set_anchors_preset(Control.PRESET_FULL_RECT)
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lm: ShaderMaterial = ShaderMaterial.new()
	lm.shader = preload("res://shaders/lens.gdshader")
	lens.material = lm
	under.add_child(lens)
	var at: Vector2 = _pair("at", Vector2(424, 384))
	hero = Figure.new(map, "body_f01", at)
	add_child(hero)
	_people()
	_marks()
	_words()
	pitch = float(args.get("pitch", str(pitch)))
	yaw = float(args.get("yaw", "0"))
	zoom = float(args.get("zoom", "1"))
	hide_mode = int(args.get("hide", str(hide_mode)))
	time_to = float(args.get("night", "0"))
	stage.set_night(time_to)
	for k: String in args.get("off", "").split(",", false):
		on[k] = false
	_apply()
	look = map.world(hero.at)
	get_viewport().scaling_3d_scale = clampf(float(args.get("scale", "1")), 0.25, 1.0)
	if args.has("bench"):
		_measure(int(args["bench"]) if not args["bench"].is_empty() else 40)
	if args.has("selftest"):
		add_child(SelfTest.new(self))
	if args.has("shot"):
		_shoot.call_deferred()


## Walks the round and times it; F9, or --bench (which quits when done).
func _measure(seconds: int) -> void:
	report = ""
	bench = Bench3D.new(self, seconds)
	bench.done.connect(func(text: String) -> void:
		report = text
		bench.queue_free()
		bench = null
		if args.has("bench"):
			get_tree().quit())
	add_child(bench)


func _pair(key: String, d: Vector2) -> Vector2:
	if not args.has(key):
		return d
	var p: PackedStringArray = args[key].split(",")
	return Vector2(p[0].to_float(), p[1].to_float())


func _people() -> void:
	for v: Dictionary in stage.sc["villagers"]:
		var way: Array[Vector2] = []
		for leg: Array in v["day"]:
			for c: Array in leg:
				var p: Vector2 = Vector2(c[0] * 16.0 + 8.0, c[1] * 16.0 + 12.0)
				if way.is_empty() or way[-1] != p:
					way.append(p)
		var f: Figure = Figure.new(map, str(v["id"]) + "_f01", way[0])
		f.tone = Color(0, 0, 0, 0)
		add_child(f)
		folk.append({"fig": f, "way": way, "next": 0, "rest": 0.0})
	var m: Figure = Figure.new(map, "merchant_f01", Vector2(30 * 16 + 8, 22 * 16 + 12))
	m.tone = Color(0, 0, 0, 0)
	add_child(m)
	folk.append({"fig": m, "way": [] as Array[Vector2], "next": 0, "rest": 0.0})
	for p: Vector2 in [Vector2(536, 420), Vector2(300, 345), Vector2(196, 418), Vector2(630, 420), Vector2(420, 212)]:
		var q: Vector2 = p
		for k: int in 200:
			if map.can_stand(q):
				break
			q = p + Vector2.from_angle(k * 2.4) * k * 0.6
		var e: Foe = Foe.new()
		e.home = q
		e.fig = Figure.new(map, "heretic_knife_f01", q)
		e.fig.tone = Color(0.95, 0.3, 0.2, 0.6)
		add_child(e.fig)
		foes.append(e)


func _marks() -> void:
	ring = MeshInstance3D.new()
	ring.mesh = ImmediateMesh.new()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	ring.material_override = m


func _words() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	var font: Font = preload("res://art/fonts/Galmuri9.ttf")
	label = Label.new()
	small = Label.new()
	for l: Label in [label, small]:
		l.add_theme_font_override(&"font", font)
		l.add_theme_font_size_override(&"font_size", 20)
		l.add_theme_color_override(&"font_color", Color(1.0, 0.95, 0.84))
		l.add_theme_color_override(&"font_outline_color", Color(0.12, 0.07, 0.07, 0.9))
		l.add_theme_constant_override(&"outline_size", 6)
		l.add_theme_constant_override(&"line_spacing", 4)
		layer.add_child(l)
	label.position = Vector2(16, 12)
	small.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	small.position = Vector2(1280 - 230, 12)
	small.size = Vector2(214, 30)
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.visible = not args.has("clean")
	small.visible = label.visible


func _apply() -> void:
	stage.env.glow_enabled = on["glow"]
	stage.env.ssao_enabled = on["ao"]
	stage.sun.shadow_enabled = on["shadow"]
	stage.altar_light.shadow_enabled = on["shadow"]
	lens.visible = on["dof"]
	Figure.see_behind = hide_mode == 1
	RenderingServer.global_shader_parameter_set(&"fade", 1.0 if hide_mode == 2 else 0.0)


func _unhandled_input(ev: InputEvent) -> void:
	var b: InputEventMouseButton = ev as InputEventMouseButton
	if b != null and b.pressed:
		if b.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(zoom / 1.08, 0.5)
		elif b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(zoom * 1.08, 2.2)
		elif b.button_index == MOUSE_BUTTON_RIGHT:
			_wall()
		return
	var k: InputEventKey = ev as InputEventKey
	if k == null or not k.pressed or k.echo or (bench != null and k.physical_keycode != KEY_ESCAPE):
		return
	match k.physical_keycode:
		KEY_1:
			bow = false
		KEY_2:
			bow = true
		KEY_T:
			time_to = fmod(time_to + 0.5, 1.5)
		KEY_F:
			hide_mode = (hide_mode + 1) % 3
		KEY_Z:
			on["dof"] = not on["dof"]
		KEY_X:
			on["glow"] = not on["glow"]
		KEY_C:
			on["shadow"] = not on["shadow"]
		KEY_V:
			on["ao"] = not on["ao"]
		KEY_R:
			yaw = 0.0
			pitch = 38.3
			zoom = 1.0
		KEY_B:
			var i: int = SCALES.find(get_viewport().scaling_3d_scale)
			get_viewport().scaling_3d_scale = SCALES[(i + 1) % SCALES.size()]
		KEY_F9:
			if bench == null:
				_measure(40)
		KEY_F1:
			if not report.is_empty():
				report = ""
			else:
				label.visible = not label.visible
				small.visible = label.visible
		KEY_F11:
			var w: Window = get_window()
			w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		KEY_ESCAPE:
			get_tree().quit()
	_apply()


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	stage.step(delta)
	if absf(stage.night - time_to) > 0.001:
		stage.set_night(move_toward(stage.night, time_to, delta * 0.45))
	_turn(delta)
	_hero(delta)
	_folk(delta)
	_foes(delta)
	_shots(delta)
	_camera(delta)
	for f: Figure in Figure.all:
		f.step(delta)
	_draw_marks()
	small.text = "%d fps" % Engine.get_frames_per_second()
	label.text = "WASD 걷기   마우스 겨누기   왼쪽 클릭 공격 (1 칼, 2 활: 지금 %s)   오른쪽 클릭 벽 놓기·치우기\nT 시간 (%s)   F 가려질 때 (%s)   휠 확대   Q E 돌리기   [ ] 기울기 %d도   R 되돌리기\nZ 흐림 %s   X 빛 번짐 %s   C 그림자 %s   V 틈새 그늘 %s   B 해상도 %d%%\nF1 글자 숨기기   F11 전체 화면   F9 속도 재기 (약 1분)   Esc 끝내기" % [
		"활" if bow else "칼", TIMES[int(round(time_to * 2.0))], HIDES[hide_mode], roundi(pitch), _yes("dof"), _yes("glow"), _yes("shadow"), _yes("ao"), roundi(get_viewport().scaling_3d_scale * 100.0)]
	if bench != null:
		label.text = "속도를 재는 중 (%d / %d)" % [bench.at_pass() + 1, Bench3D.PASSES.size()]
	elif not report.is_empty():
		label.text = report + "\nF1 닫기"


func _yes(k: String) -> String:
	return "켬" if on[k] else "끔"


func _key(a: Key, b: Key = KEY_NONE) -> bool:
	return Input.is_physical_key_pressed(a) or (b != KEY_NONE and Input.is_physical_key_pressed(b))


func _turn(delta: float) -> void:
	yaw = clampf(yaw + (float(_key(KEY_E)) - float(_key(KEY_Q))) * 60.0 * delta, -60.0, 60.0)
	pitch = clampf(pitch + (float(_key(KEY_BRACKETRIGHT)) - float(_key(KEY_BRACKETLEFT))) * 25.0 * delta, 20.0, 65.0)
	Figure.pitch = deg_to_rad(pitch)
	Figure.yaw = deg_to_rad(yaw)


func _hero(delta: float) -> void:
	var dir: Vector2 = Vector2(float(_key(KEY_D, KEY_RIGHT)) - float(_key(KEY_A, KEY_LEFT)), float(_key(KEY_S, KEY_DOWN)) - float(_key(KEY_W, KEY_UP)))
	if bench != null:
		dir = bench.way()
	dir = dir.rotated(-deg_to_rad(yaw)) if yaw != 0.0 else dir
	_aim()
	if (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or (bench != null and bench.strikes())) and not hero.busy():
		hero.face(aim_at - hero.at)
		hero.play("bow" if bow else "sword", true)
		_struck = false
	if hero.busy():
		if not _struck and hero.clock > (0.3 if bow else 0.14):
			_struck = true
			_strike()
		dir *= 0.35
	elif dir != Vector2.ZERO:
		hero.face(dir)
		hero.play("walk")
	else:
		hero.play("idle")
	hero.at = map.walk(hero.at, dir, WALK * delta * minf(dir.length(), 1.0))
	RenderingServer.global_shader_parameter_set(&"hero", map.world(hero.at, 11.0))
	stage.near_light.position = map.world(hero.at, 26.0) + Vector3(0, 0, 1.1)


func _aim() -> void:
	if args.has("aim"):
		aim_at = _pair("aim", Vector2.ZERO)
		return
	if bench != null:
		aim_at = hero.at + Vector2(60, 10)
		return
	var m: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = cam.project_ray_origin(m)
	var way: Vector3 = cam.project_ray_normal(m)
	# on a foe's body counts as on the foe (the game: Arena.pick_points_at)
	aim_at = map.hit(from, way)
	for e: Foe in foes:
		if e.hp > 0:
			var mid: Vector3 = map.world(e.fig.at, 12.0)
			if (mid - from).cross(way).length() < 0.62:
				aim_at = e.fig.at


func _strike() -> void:
	if aim_at == Vector2.INF:
		return
	var d: Vector2 = (aim_at - hero.at).normalized()
	if bow:
		var s: Shot = Shot.new()
		s.at = hero.at + d * 6.0
		s.dir = d
		s.left = 190.0
		s.up = 11.0
		s.node = MeshInstance3D.new()
		var b: BoxMesh = BoxMesh.new()
		b.size = Vector3(0.75, 0.07, 0.07)
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = Color(0.93, 0.8, 0.55)
		b.material = m
		s.node.mesh = b
		add_child(s.node)
		shots.append(s)
		return
	for e: Foe in foes:
		var q: Vector2 = e.fig.at - hero.at
		if e.hp > 0 and q.length() < 30.0 and absf(d.angle_to(q)) < deg_to_rad(65.0):
			_hurt(e)


func _hurt(e: Foe) -> void:
	e.hp -= 1
	e.fig.flash = 1.0
	e.fig.face(hero.at - e.fig.at)
	if e.hp <= 0:
		e.fig.play("death", true)
		e.back = 3.0
	else:
		e.fig.play("hurt", true)


func _shots(delta: float) -> void:
	for s: Shot in shots.duplicate():
		var gone: bool = false
		for k: int in 3:
			var px: float = ARROW * delta / 3.0
			s.at += s.dir * px
			s.left -= px
			if s.left <= 0.0 or map.stops(s.at):
				gone = true
			for e: Foe in foes:
				if e.hp > 0 and not gone and (e.fig.at + Vector2(0, -3)).distance_to(s.at) < 8.0:
					_hurt(e)
					gone = true
			if gone:
				break
		if gone:
			s.node.queue_free()
			shots.erase(s)
			continue
		var a: Vector3 = map.world(s.at, s.up)
		s.node.position = a
		s.node.rotation.y = -atan2(s.dir.y / map.a, s.dir.x)


func _wall() -> void:
	if aim_at == Vector2.INF:
		return
	var c: Vector2i = Vector2i((aim_at / 16.0).floor())
	if walls.has(c):
		walls[c].queue_free()
		walls.erase(c)
		map.put(c, 65535, false)
	elif map.free_cell(c):
		map.put(c, 65535, true)
		if not map.can_stand(hero.at):
			map.put(c, 65535, false)
			return
		var n: MeshInstance3D = stage.solid("wall")
		n.position = map.world(Vector2(c) * 16.0 + Vector2(8, 8))
		walls[c] = n


func _folk(delta: float) -> void:
	for v: Dictionary in folk:
		var f: Figure = v["fig"]
		var way: Array[Vector2] = v["way"]
		if way.size() < 2:
			f.play("idle")
			continue
		if v["rest"] > 0.0:
			v["rest"] -= delta
			f.play("idle")
			continue
		var to: Vector2 = way[v["next"]]
		var d: Vector2 = to - f.at
		if d.length() < 1.0:
			v["next"] = (int(v["next"]) + 1) % way.size()
			if int(v["next"]) % 11 == 0:
				v["rest"] = 3.0
			continue
		f.face(d)
		f.play("walk")
		f.at += d.limit_length(30.0 * delta)


func _foes(delta: float) -> void:
	for e: Foe in foes:
		if e.hp <= 0:
			e.back -= delta
			if e.back <= 0.0:
				e.hp = 3
				e.fig.play("idle")
		elif not e.fig.busy():
			e.fig.play("idle")
			e.fig.face(hero.at - e.fig.at)


func _camera(delta: float) -> void:
	var want: Vector3 = map.world(hero.at, 8.0)
	look = look.lerp(want, 1.0 - exp(-delta * 9.0)) if bench == null else want
	var dist: float = VIEW_PX / 16.0 * zoom / 2.0 / tan(deg_to_rad(FOV / 2.0))
	var back: Vector3 = Vector3(0, sin(deg_to_rad(pitch)), cos(deg_to_rad(pitch))).rotated(Vector3.UP, deg_to_rad(yaw))
	cam.position = look + back * dist
	cam.look_at(look)
	stage.env.fog_depth_begin = dist + 14.0
	stage.env.fog_depth_end = dist + 75.0


## The aimed cell's edge and a dotted line to it, laid on the ground.
func _draw_marks() -> void:
	var im: ImmediateMesh = ring.mesh
	im.clear_surfaces()
	if aim_at == Vector2.INF or args.has("clean") or bench != null:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var c: Vector2 = (aim_at / 16.0).floor() * 16.0
	var gold: Color = Color(1.0, 0.86, 0.45, 0.85)
	for e: Array in [[0, 0, 16, 1], [0, 15, 16, 1], [0, 1, 1, 14], [15, 1, 1, 14]]:
		_patch(im, c + Vector2(e[0], e[1]), Vector2(e[2], e[3]), gold)
	var d: Vector2 = aim_at - hero.at
	var n: int = int(minf(d.length(), 190.0) / 9.0)
	for k: int in range(1, n):
		_patch(im, hero.at + d.normalized() * k * 9.0 - Vector2.ONE, Vector2(2, 2), Color(1, 0.95, 0.8, 0.6))
	im.surface_end()


func _patch(im: ImmediateMesh, p: Vector2, s: Vector2, col: Color) -> void:
	var q: Array[Vector3] = []
	for o: Vector2 in [Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]:
		q.append(map.world(p + o, 0.6))
	for i: int in [0, 1, 2, 0, 2, 3]:
		im.surface_set_color(col)
		im.surface_add_vertex(q[i])


func _shoot() -> void:
	for k: int in int(args.get("frames", "12")):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args["shot"])
	print("shot ", args["shot"])
	get_tree().quit()
