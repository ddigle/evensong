extends SceneTree
## Films what a villager says (SpeechBubble) from the corners and edges of the picture, with the bars, the soup's line and two notes in the top corners:
##   script|film.gd|--map=new --look=ma --seed=9 --time=9000 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/says_<where>.png; "gone": the speaker is out of the picture and nothing is shown, "back": the rest of it as he is in it again.
const PLACES: Dictionary[String, Vector2] = {"top_left": Vector2(0.06, 0.2), "left": Vector2(0.04, 0.45), "top": Vector2(0.45, 0.16), "top_right": Vector2(0.93, 0.2),
	"right": Vector2(0.96, 0.5), "foot_left": Vector2(0.06, 0.9), "foot": Vector2(0.45, 0.95), "foot_right": Vector2(0.94, 0.9), "gone": Vector2(-0.25, 0.2), "back": Vector2(0.06, 0.2)}
var _out: String = ""
var _main: Main
var _him: VillagerView


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	while not current_scene is Main:
		await process_frame
	_main = current_scene
	if DisplayServer.get_name() == "headless":
		await process_frame
		_main.add_child(View3D.new(_main))  # the course alone, for its numbers
	while _main.folk == null or View3D.live == null:
		await process_frame
	_main.player.local_input = false
	await _wait(120)
	_main.world_progress().served.append(&"farmer")
	_main.player.meal.soup = 36000
	for v: VillagerView in _main.folk.views:
		if v.id == &"farmer":
			_him = v
	for where: String in PLACES:
		var w: Vector2 = root.get_visible_rect().size
		_main.player.teleport(_him.position + _main.player.sim_position - View3D.live.ground_under(w * PLACES[where]))
		_main.camera.follow()
		await _wait(20)
		if where != "gone" and where != "back":
			_main.hud._note_until.fill(1)
			await _wait(4)
			_main.hud.note("해가 집니다 · 밤에는 이단이 늘어납니다", 30000)
			_main.hud.note("제단 빛 안은 안전합니다", 30000)
			_main.folk.say(&"farmer", "안녕하세요! 바쁘지 않으시면 저 좀 도와주실래요?")
		await _wait(20)
		await _shot(where)
	quit()


func _shot(where: String) -> void:
	var b: SpeechBubble = _him.bubble
	var px: float = View3D.live.cards.said
	var on: Rect2i = Rect2i(Rect2((Vector2(b.place().position) + b.shown_at()) * px, Vector2(b.place().size) * px))
	print("FILM says_%s: him=%s away=%s bubble=%s lies_on=%s" % [where, View3D.live.on_screen(_him.position).round(), b._away, on,
		_main.hud.top_corners().filter(func(r: Rect2i) -> bool: return r.intersects(on)) if b.visible and not b._away else []])
	if DisplayServer.get_name() == "headless" or _out.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/says_%s.png" % [_out, where])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
