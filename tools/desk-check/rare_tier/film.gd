extends SceneTree
## Films the rare zone before and after the altar's first tier (Config.CREATURES `tier`): three foxes; the archer's page with the stag not come yet; the farmer's
## word the next morning; each of the three kinds. For list.txt:
##   script|film.gd|--seed=8 --class=archer --test-no-spawns --weather=clear --time=9000 --tag=oak
##   script|film.gd|--map=new --seed=8 --class=archer --test-no-spawns --weather=clear --time=9000 --tag=river
## The creatures are brought together round the zone's middle, resting, for the picture; which they are is the game's own.
## Pictures: OUT/<oak | river>_<1_foxes | 2_page | 3_word | 4_each>.png
var _out: String = ""
var _blind: bool = false
var _main: Main
var _tag: String = "oak"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	for a: String in OS.get_cmdline_user_args():
		_tag = a.trim_prefix("--tag=") if a.begins_with("--tag=") else _tag
	_main.player.local_input = false
	await _wait(60)
	await _in_zone("1_foxes")
	_main.toggle_collection()
	var rows: PackedInt32Array = Collection.page_rows("archer")
	for i: int in rows.size():
		if Collection.row_at(rows[i])["id"] == &"take_silver_stag":
			_main.hud.collection.turn_to("archer", i)
	await _wait(10)
	await _shot("2_page")
	_main.close_collection()

	var home: Vector2 = _main.world.spawn_point(0)
	_main.player.teleport(home)
	_main.camera.follow()
	_main.world_progress().altar_tier = 1
	_main.world.altar_tier_changed()
	_main.raise_village(true)
	await _wait(200)  # long enough for the kinds to change, he far off or not
	_main.world_progress().begin_day(_main.world_progress().day + 1)
	await _wait(60)  # they go about the new day
	for v: VillagerView in _main.folk.views:
		v.bubble.hush()
	_main.folk._hails.clear()
	_main.hello = VillagerHello.new()
	_main.put_test_hello(&"farmer")
	var waited: int = 0
	while _main.folk._hails.is_empty() and waited < 600:
		await physics_frame
		waited += 1
	await _wait(60)
	await _shot("3_word")
	await _in_zone("4_each")
	quit()


func _in_zone(what: String) -> void:
	var herd: Creatures = _main.arenas[Config.MAP_SURFACE].herd
	var mid: Vector2 = _main.world.data.rare_zone.center_px()
	var at: int = 0
	for c: CreatureSim in herd.list:
		if c.rare() and c.alive():
			var feet: Vector2 = mid + Vector2(-56.0 + 56.0 * at, -40.0)
			c.pos = feet if Movement.can_stand(_main.world.data, feet) else c.pos
			herd.rest(c)
			c.state_ticks = -100000
			at += 1
	_main.player.teleport(mid + Vector2(0.0, 24.0))
	_main.camera.follow()
	await _wait(40)
	await _shot(what)


func _shot(what: String) -> void:
	var kinds: Array[StringName] = []
	for c: CreatureSim in _main.arenas[Config.MAP_SURFACE].herd.list:
		if c.rare() and c.alive():
			kinds.append(c.kind)
	var said: Array = _main.folk.views.filter(func(v: VillagerView) -> bool: return v.bubble != null and v.bubble.visible).map(func(v: VillagerView) -> PackedStringArray: return v.bubble.lines)
	print("FILM %s_%s: tier=%d %s said=%s" % [_tag, what, _main.world_progress().altar_tier, kinds, said])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _tag, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
