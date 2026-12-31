extends SceneTree
## Films the day one villager thinks of what it wants at midday only (VillagerTalk.late): the table in the morning, the row under the next step's line before and
## after, the call as he comes near it then, and its request. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=9000 --test-altar-tier=1 --test-no-spawns --test-no-creatures --weather=clear
##   script|film.gd|--village=oak --seed=8 --time=9000 --test-altar-tier=1 --test-no-spawns --test-no-creatures --weather=clear --tag=oak
## Pictures: OUT/late<tag>_<1_table | 2_morning | 3_row | 4_calls | 5_asks | 6_table>.png; the words on stdout.

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _tag: String = ""
var _id: StringName = &""


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			_tag = "_" + a.trim_prefix("--tag=")
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	while _main.folk == null or _main.visit == null:
		await physics_frame
	_main.player.local_input = false
	var p: WorldProgress = _main.world_progress()
	_main._next_met.assign([Crafting.WORKBENCH, Crafting.ANVIL])  # on to the leader
	_main.player.inventory.add(Main.weapon_wanted(_main.player.inventory, _main.player.class_id()), 1)
	_main.raise_village(true)
	p.day_tier = 1
	p.day = 8
	while VillagerTalk.late(_main.world.data.world_seed, p.day, p.day_tier).is_empty():
		p.day += 1
	_id = VillagerTalk.late(_main.world.data.world_seed, p.day, p.day_tier)
	_main.put_test_tale(&"innkeeper")
	await _wait(400)
	_main.pick_up()
	await _wait(8)
	await _shot("1_table")
	_main.pick_up()  # the card is put away
	for id: StringName in VillagerTalk.IDS:
		_main.hello.met(id, _main.visit.today)
	await _wait(60)
	await _shot("2_morning")
	_main.day_clock.set_ticks(VillagerTalk.LATE_AT - 60)
	await _wait(200)
	await _shot("3_row")
	var its: Array[VillagerView] = []
	its.assign(_main.folk.views.filter(func(v: VillagerView) -> bool: return v.id == _id))
	_main.visit._rare_told = true  # another day's word
	for i: int in 900:
		if i % 60 == 0 and its[0].position.distance_to(_main.player.sim_position) > 3 * Config.TILE:  # it goes about its day
			_beside(its[0].position)
		await physics_frame
		if its[0].bubble.talking():
			break
	await _wait(12)
	await _shot("4_calls")
	await _wait(200)
	_main.talk_to(_id)
	await _wait(12)
	await _shot("5_asks")
	await _wait(300)
	_main.put_test_tale(&"innkeeper")
	await _wait(60)
	_main.pick_up()
	await _wait(8)
	await _shot("6_table")
	quit()


func _beside(at: Vector2) -> void:
	for off: Vector2 in [Vector2(0, 40), Vector2(40, 0), Vector2(-40, 0), Vector2(0, -40)] as Array[Vector2]:
		if Movement.can_stand(_main.world.data, at + off):
			_main.player.teleport(at + off)
			_main.camera.follow()
			return


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	var said: Array[String] = []
	for v: VillagerView in _main.folk.views:
		if v.bubble.talking():
			said.append("%s: %s" % [v.id, " ".join(v.bubble.lines)])
	print("FILM late%s %s tick=%d who=%s row=\"%s\" said=%s board=%s" % [_tag, what, _main.day_clock.ticks, _id, _main.hud.next_hint, said,
		InfoCard.rows_of(_main.hud.board) if _main.hud.board != null else []])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/late%s_%s.png" % [_out, _tag, what])
