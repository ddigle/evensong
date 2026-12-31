extends SceneTree
## Films the innkeeper's table (VillageTales): what she says of it, the table by day before F and with the day's requests on the card, two of them in the bag and
## one served, then the table alone and at dusk. For list.txt, once for each village:
##   script|film.gd|--map=new --seed=9 --time=21000 --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/table_<village>_<gives | before | card | away | dusk>.png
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
	_name = str(Village.Kind.keys()[Village.kind_of(_main.world.data)]).to_lower()
	var p: WorldProgress = _main.world_progress()
	_main.put_test_favour(&"innkeeper", false)
	await _wait(60)
	_main.talk_to(&"innkeeper")  # she has what she asked for
	await _wait(5)
	p.tales[&"innkeeper"] = VillageTales.GIVES + 1
	_main.visit._tells.clear()
	_main.talk_to(&"innkeeper")
	await _wait(75)
	await _shot("gives")
	_main.hud._note_until.fill(1)
	await _wait(420)  # her bubble is gone
	_main.put_test_tale(&"innkeeper")
	p.served.clear()
	print("FILM   the player on tile %s, F's tiles %s" % [Aim.feet_cell(_main.player.sim_position) - Village.origin_of(_main.world.data),
		VillageTales.tiles(_main.world.data, &"innkeeper").map(func(c: Vector2i) -> Vector2i: return c - Village.origin_of(_main.world.data))])
	for id: StringName in [&"farmer", &"innkeeper"] as Array[StringName]:
		var r: VillagerTalk.Request = _main.visit.open_request(id, p)
		_main.player.inventory.add(r.item, r.count if id == &"farmer" else 1)
	p.served.append(&"smith")
	await _wait(60)
	await _shot("before")
	_main.hud._note_until.fill(1)
	await _wait(5)
	_main.pick_up()
	await _wait(8)
	await _shot("card")
	_main.pick_up()
	await _wait(8)
	await _shot("away")
	_main.day_clock.set_ticks(Config.DAY_TICKS - 60)
	await _wait(240)
	await _shot("dusk")
	quit()


func _shot(name: String) -> void:
	var said: PackedStringArray = []
	for v: VillagerView in _main.folk.views:
		if v.id == &"innkeeper" and v.bubble != null and v.bubble.visible:
			said = v.bubble.lines
	var card: PackedStringArray = []
	if _main.hud.board != null:
		for row: Array in InfoCard.rows_of(_main.hud.board):
			card.append(" ".join(row.map(func(seg: Array) -> String: return str(seg[1]))))
	print("FILM table_%s_%s: said=%s | F=%s | card=%s | notes=%s" % [_name, name, " ".join(said), _main.hud.prompt, " / ".join(card), " / ".join(_main.hud._note_texts)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/table_%s_%s.png" % [_out, _name, name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
