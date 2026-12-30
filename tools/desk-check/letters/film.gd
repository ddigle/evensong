extends SceneTree
## Films a new map's names, numbers and speech (MapCam.letter, View3D._stand_over): the same three people at the top, the middle and the foot of the window with
## their names over their heads and a number each, then with the names under their feet, then a long bubble at the window's foot, its left and its right edge.
## In the window as it is, in one of 960x540 (what --scale=2 gives) and in one of 1440x960 (as many px as a Surface draws at 2880x1920 by its step 0.5).
## For list.txt: script|film.gd|--map=new --seed=9 --time=9000 --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
## (once more with --test-words=4.6: the letters as large as asked, not made whole). Pictures: OUT/letters_<window>[_<asked>]_<over | under | foot | left | right>.png
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(960, 540), Vector2i(1440, 960)]
const AT: PackedVector2Array = [Vector2(0.36, 0.24), Vector2(0.42, 0.55), Vector2(0.34, 0.92)]
const LONG: String = "안녕하세요. 오늘은 볕이 좋아서 흙냄새가 진하네요. 등불을 하나 더 켜면 저 너머까지 걸어가 볼 수 있을 것 같습니다."
var _out: String = ""
var _blind: bool = false
var _main: Main
var _view: View3D
var _name: String = ""


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main:
		await process_frame
	_main = current_scene
	while _main.folk == null:
		await physics_frame
	if _blind:
		_view = View3D.new(_main)
		_main.add_child(_view)
	while View3D.live == null:
		await process_frame
	_view = View3D.live
	_main.player.local_input = false
	await _wait(30)
	_main.set_physics_process(false)  # nobody goes anywhere
	var folk: Array[VillagerView] = []
	for v: VillagerView in _main.folk.views:
		v.visible = folk.size() < 3
		v.modulate.a = 1.0
		if v.visible:
			folk.append(v)
	var asked: float = CliOptions.current().test_words
	for size: Vector2i in SIZES:
		root.size = size
		_name = "%dx%d%s" % [size.x, size.y, "" if asked == 0.0 else "_%.1f" % asked]
		await _wait(20)
		var window: Vector2 = root.get_visible_rect().size
		for i: int in 3:
			folk[i].position = _view.ground_under(window * AT[i]).round()
			folk[i].facing = RigData.Dir.SOUTH
		for low: bool in [false, true] as Array[bool]:
			for v: VillagerView in folk:
				v.show_name(true, v.position + Vector2(0.0, -20.0) if low else Vector2.INF)
			await _wait(20)
			for v: VillagerView in folk:
				_measure(v, low)
				if not low:
					Feel._live._number(v, v.position + Vector2(26.0, 0.0), 30, 128, 0)
			await _wait(6)
			await _shot("under" if low else "over")
		for at: Array in [["foot", Vector2(0.5, 0.97)], ["left", Vector2(0.02, 0.6)], ["right", Vector2(0.98, 0.95)]] as Array[Array]:
			for v: VillagerView in folk:
				v.show_name(false)
			var what: String = at[0]
			var part: Vector2 = at[1]
			folk[0].position = _view.ground_under(window * part).round()
			folk[0].say(LONG)
			await _wait(30)
			var b: SpeechBubble = folk[0].bubble
			var box: Rect2 = Rect2(b.place())
			var big: float = _view.cards.said * _view.cards.screen  # what is said has a layer of its own
			var from: Vector2 = (b.shown_at() + box.position) * big
			var to: Vector2 = (b.shown_at() + box.end) * big
			print("FILM letters_%s_%s: bubble %.0f,%.0f to %.0f,%.0f of %dx%d in=%s" % [_name, what, from.x, from.y, to.x, to.y, size.x, size.y, Rect2(Vector2.ZERO, size).encloses(Rect2(from, to - from))])
			await _shot(what)
			folk[0].bubble.hush()
	quit()


## Px `p` of the upper picture on the window (its own px). The view's own middle is not the map's corner (View3D._set_middle).
func _on_screen(p: Vector2) -> Vector2:
	return _view.cam.unproject_position(_view.cards.lies(p) + _view.position) * Vector2(root.size) / root.get_visible_rect().size


func _measure(v: VillagerView, low: bool) -> void:
	var c: Cards3D.Card = _view.cards._of[v]
	var top: Vector2 = c.loft_at + Vector2(0.0, v.tag.position.y + HeadName.TOP_Y)
	var a: Vector2 = _on_screen(top)
	var b: Vector2 = _on_screen(top + Vector2(UiText.width(v.tag.text), UiText.LINE))
	var ground: Vector2 = _view.cam.unproject_position(_view.ground.at(c.at, 0.0 if low else MapCam.FIGURE_PX) + _view.position) * Vector2(root.size) / root.get_visible_rect().size
	print("FILM letters_%s_%s: %s name %.1f x %.1f px, %.2f a px; its %s %.1f px from his %s at y=%.0f" % [_name, "under" if low else "over", v.id, b.x - a.x, b.y - a.y, (b.y - a.y) / UiText.LINE,
		"top" if low else "foot", a.y - ground.y if low else ground.y - b.y, "feet" if low else "head", ground.y])


func _shot(name: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/letters_%s_%s.png" % [_out, _name, name])


func _wait(n: int) -> void:
	for i: int in n:
		await process_frame
