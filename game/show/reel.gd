extends Node
## Skill show (branch feat/skill-show, not for main): plays the skills named in --show-reel=<a,b> one after another in the running game,
## each twice, and prints what they cost. Off without it.

const NAMES: Dictionary[String, String] = {"judgement": "심판의 검", "bulwark": "빛의 성벽", "star_rain": "별비", "spirit_herd": "숲의 영혼들", "evening_bell": "저녁 종",
	"rose_window": "장미창", "dawn_wings": "새벽의 날개", "upheaval": "대지 융기", "bright_vein": "빛나는 광맥", "night_forest": "하룻밤 숲", "moon_caps": "달버섯"}

var _ports: Array[RID] = []


func _ready() -> void:
	var what: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--show-reel="):
			what = a.get_slice("=", 1)
	if what.is_empty():
		queue_free()
		return
	_go(what.split(","))


func _go(what: PackedStringArray) -> void:
	var tree: SceneTree = get_tree()
	while not tree.current_scene is Main or View3D.live == null:
		await tree.process_frame
	var m: Main = tree.current_scene as Main
	for i: int in 40:
		await tree.process_frame
	m.player.teleport(_stage(m))
	m.player.local_input = false
	for n: Node in m.get_children():
		if n is CanvasLayer:
			(n as CanvasLayer).visible = false
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var word: Label = Label.new()
	word.position = Vector2(8.0, 6.0)
	layer.add_child(word)
	SkillShow.ready_all()
	for i: int in 90:
		await tree.process_frame
	var s: SkillShow = SkillShow.new()
	s.setup(m)
	var v: CombatView = m.combat_views[m.current_map]
	tree.process_frame.connect(func() -> void:
		m.player.vitals.hp = maxi(m.player.vitals.hp, 60)
		for h: Heretic in v.heretics.values():
			h.stun_stars.modulate.a = 0.0
			h.marks.modulate.a = 0.0)
	var root: Window = tree.root
	_ports = [root.get_viewport_rid()]
	for q: Node in root.find_children("*", "SubViewport", true, false):
		_ports.append((q as SubViewport).get_viewport_rid())
	for r: RID in _ports:
		RenderingServer.viewport_set_measure_render_time(r, true)
	print("REEL %s window=%s" % [RenderingServer.get_video_adapter_name(), root.size])
	for id: String in what:
		word.text = NAMES.get(id, id)
		for turn: int in 2:
			await _one(s, id, turn)
	tree.quit()


func _one(s: SkillShow, id: String, turn: int) -> void:
	var tree: SceneTree = get_tree()
	var calm: PackedFloat32Array = []
	var gpu: PackedFloat32Array = []
	var ms: PackedFloat32Array = []
	for i: int in 50:
		await tree.process_frame
		if i >= 20:
			calm.append(_gpu())
	var over: Array[bool] = [false]
	var run: Callable = func() -> void:
		await s.play(id)
		over[0] = true
	run.call()
	var last: int = Time.get_ticks_usec()
	var begun: int = last
	while not over[0]:
		await tree.process_frame
		var now: int = Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
		gpu.append(_gpu())
	calm.sort()
	gpu.sort()
	ms.sort()
	var n: int = gpu.size()
	print("REEL %-13s turn=%d fps=%.1f gpu calm=%.2f mid=%.2f p95=%.2f max=%.2f frame p99=%.1f max=%.1f scale=%.2f" % [id, turn, n * 1e6 / (last - begun), calm[calm.size() / 2],
		gpu[n / 2], gpu[int(n * 0.95)], gpu[-1], ms[int(n * 0.99)], ms[-1], tree.root.scaling_3d_scale])


func _gpu() -> float:
	var t: float = 0.0
	for r: RID in _ports:
		t += RenderingServer.viewport_get_measured_render_time_gpu(r)
	return t


## An open meadow near the village, with some things round it.
static func _stage(m: Main) -> Vector2:
	var d: WorldData = m.player.data
	var mid: Vector2i = Vector2i((d.altar_center_px() / 16.0).floor())
	var best: Vector2i = mid
	var least: float = INF
	for y: int in range(-34, 35, 2):
		for x: int in range(-46, 47, 2):
			var c: Vector2i = mid + Vector2i(x, y)
			if Vector2(x, y).length() < 24.0:
				continue
			var bad: float = _shut(d, c + Vector2i(3, 0), 6) * 10.0 + _shut(d, c + Vector2i(7, 0), 4) * 6.0
			if bad >= least:
				continue
			bad -= minf(_shut(d, c + Vector2i(3, 0), 11), 14)
			if bad < least:
				least = bad
				best = c
	return (Vector2(best) + Vector2(0.5, 0.9)) * 16.0


static func _shut(d: WorldData, c: Vector2i, r: int) -> int:
	var n: int = 0
	for y: int in range(-r, r + 1):
		for x: int in range(-r, r + 1):
			var q: Vector2i = c + Vector2i(x, y)
			if not d.in_bounds(q) or d.get_value(WorldData.Layer.PLACEABLE, q) != 0 or not Movement.can_stand(d, (Vector2(q) + Vector2(0.5, 0.9)) * 16.0) or Walls.is_wall(d, q) or Purify.is_corrupted(d, q):
				n += 1
	return n
