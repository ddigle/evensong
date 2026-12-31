extends SceneTree
## Films what villager --test-hello=<id> says on three days running as somebody brings all it asked for: as he comes near (NamesKo.villager_brought), then as he
## hands it over; the farmer had nothing to water on any of them (VillagerTalk.Visit.same_again). For list.txt:
##   script|film.gd|--map=new --seed=8 --time=9000 --test-hello=farmer --test-no-spawns --test-no-creatures
##   script|film.gd|--map=new --seed=8 --time=21000 --test-altar-tier=1 --test-hello=smith --test-no-spawns --test-no-creatures
## Pictures: OUT/words_<id>_<day>_<near | hands>.png; the words on stdout.

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _id: StringName = &""


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_id = CliOptions.current().test_hello
	while _main.folk == null or _main.visit == null:
		await physics_frame
	_main.player.local_input = false
	var p: WorldProgress = _main.world_progress()
	var bag: Inventory = _main.player.inventory
	for day: int in [4, 5, 7]:  # no lamps, which the farmer would tell of first
		p.day = day
		p.served.clear()
		_main.day_clock.set_ticks(21000)
		await _wait(200)
		var r: VillagerTalk.Request = _main.visit.open_request(_id, p)
		bag.clear()
		_main.put_test_hello(_id)
		_main.talk_to(_id)
		await _wait(20)
		_main.player.teleport(_main.player.sim_position + Vector2(400, 0))
		bag.add(r.item, r.count)
		await _wait(400)  # its request is read
		_main.put_test_hello(_id)
		await _wait(50)
		await _shot("%d_near" % day)
		_main.talk_to(_id)
		await _wait(50)
		await _shot("%d_hands" % day)
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	var words: String = ""
	for v: VillagerView in _main.folk.views:
		if v.id == _id and v.bubble.talking():
			words = " ".join(v.bubble.lines)
	print("FILM %s %s: %s" % [_id, what, words])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/words_%s_%s.png" % [_out, _id, what])
