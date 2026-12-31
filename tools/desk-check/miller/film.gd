extends SceneTree
## Films the miller's pinwheel (VillageTales): his tale's beginning, the new thing, his thanks once it stands; then the pinwheel: F there and what it says,
## and its sails a quarter of a second on. For list.txt, once for each village, and once in a wind:
##   script|film.gd|--map=new --seed=9 --time=21000 --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/miller_<village>_<sky>_<begins | gives | thanks | before | told | turned>.png
var _out: String = ""
var _blind: bool = false
var _main: Main
var _name: String = ""


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	while _main.folk == null:
		await physics_frame
	_main.player.local_input = false
	_name = "%s_%s" % [str(Village.Kind.keys()[Village.kind_of(_main.world.data)]).to_lower(), str(Weather.Kind.keys()[_main.weather().kind()]).to_lower()]
	var p: WorldProgress = _main.world_progress()
	_main.put_test_favour(&"miller", false)
	await _wait(60)
	var r: VillagerTalk.Request = _main.visit.open_request(&"miller", p)
	p.tales[&"miller"] = 8
	_main.talk_to(&"miller")
	await _wait(75)
	await _shot("thanks")
	p.tales[&"miller"] = 3
	_main.visit._tells.clear()
	_main.talk_to(&"miller")
	await _wait(75)
	await _shot("begins")
	p.tales[&"miller"] = 8
	_main.talk_to(&"miller")
	await _wait(75)
	await _shot("gives")
	print("FILM   asked for %s" % (r.item if r != null else &"nothing"))
	_main.hud._note_until.fill(1)
	await _wait(420)  # his bubble is gone
	_main.put_test_tale(&"miller")
	await _wait(60)
	await _shot("before")
	_main.hud._note_until.fill(1)
	await _wait(5)
	_main.pick_up()
	await _wait(8)
	await _shot("told")
	await _wait(15)
	await _shot("turned")
	quit()


func _shot(name: String) -> void:
	var said: PackedStringArray = []
	for v: VillagerView in _main.folk.views:
		if v.id == &"miller" and v.bubble != null and v.bubble.visible:
			said = v.bubble.lines
	print("FILM miller_%s_%s: said=%s | F=%s | notes=%s | refused=%s" % [_name, name, " ".join(said), _main.hud.prompt, " / ".join(_main.hud._note_texts), _main.hud.refused_now()])
	for t: String in _main.hud._note_texts:
		print("FILM   note %d px" % UiText.width(t))
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/miller_%s_%s.png" % [_out, _name, name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
