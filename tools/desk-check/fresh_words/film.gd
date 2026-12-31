extends SceneTree
## Films what villager --test-hello=<id> says on three days with the same call (Main._may_remark, VillagerTalk.Visit.remark, tells_again): as he comes near,
## at F, as he brings it, and at the two talks after that. On the later days a remark stands for the call, and for the shrine or the ore told again. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=21000 --test-altar-tier=1 --test-hello=innkeeper --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/fresh_<id>_<day>_<near | asks | hands | again | more>.png; the words and the row under the next step's line on stdout.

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
	for day: int in [4, 7, 10]:  # the same call on each (visit.today % 3), and none with the deer of the next morning
		p.day = day
		p.served.assign(VillagerTalk.IDS.filter(func(id: StringName) -> bool: return id != _id))  # the row names this one
		_main.day_clock.set_ticks(21000)
		bag.clear()
		_main.player.teleport(_main.world.spawn_point(0))
		await _wait(400)
		if day == 4:
			_main.visit._heard.clear()  # the greeting at the start was the same call
		_main.put_test_hello(_id)
		await _wait(50)
		await _shot("%d_near" % day)
		_main.talk_to(_id)
		await _wait(50)
		await _shot("%d_asks" % day)
		var r: VillagerTalk.Request = _main.visit.open_request(_id, p)
		bag.add(r.item, r.count)
		for what: String in ["hands", "again", "more"] as Array[String]:
			_main.talk_to(_id)
			await _wait(50)
			await _shot("%d_%s" % [day, what])
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	var words: String = ""
	for v: VillagerView in _main.folk.views:
		if v.id == _id and v.bubble.talking():
			words = v.bubble.words
	print("FILM %s %s: %s  [%s]" % [_id, what, words, _main.hud.next_hint])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/fresh_%s_%s.png" % [_out, _id, what])
