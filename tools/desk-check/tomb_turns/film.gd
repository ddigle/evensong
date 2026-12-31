extends SceneTree
## Films the second dungeon's sealed tomb as it is brought back (Config.TOMB_TURNS; --test-room=tomb:1 the bloated, tomb:2 a root and four hounds): what the first F
## says, the first pack as it comes up and as it stands, one of it struck down beside the others, and the elite root with the last pack.
## Pictures: OUT/tomb<turn>_<old | new>_<1_warned | 2_rising | 3_up | 4_come | 5_struck | 6_after | 7_root>.png

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
var _a: Arena
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	while _main.player == null or not _main.is_node_ready() or _main.current_map != Config.MAP_DUNGEON2:
		await physics_frame
	_a = _main.arenas[Config.MAP_DUNGEON2]
	if _a.tomb == null:
		print("FILM no tomb in this world")
		quit(1)
		return
	_main.player.local_input = false
	_a.breath = null
	_main.player.aim_sector = Aim.SECTOR_OFFSETS.find(Vector2i(0, -1))
	await _wait(60)
	_main.pick_up()
	await _shot("1_warned", 12)
	await _wait(Tomb.SURE_FROM_TICKS)
	_main.pick_up()
	var t: Tomb = _a.tomb
	if not t.is_open(_a):
		print("FILM it did not open")
		quit(1)
		return
	await _shot("2_rising", Config.TOMB_RISE_TICKS + 4)
	await _shot("3_up", 2 * Config.TOMB_STAGGER_TICKS + 4)
	await _shot("4_come", 90)
	var up: Array[HereticSim] = t.pack.filter(func(h: HereticSim) -> bool: return h.alive())
	if not up.is_empty():
		_a.hit_heretic(up[-1], 1000, _main.player.get_instance_id())
	await _shot("5_struck", 20)
	await _shot("6_after", 30)
	for i: int in 40 * 60:  # a line has 90 s
		if t.root != null:
			break
		for h: HereticSim in t.pack:
			if h.alive() and t._rising == 0:
				_a.hit_heretic(h, 1000, _main.player.get_instance_id())
		await _wait(1)
	await _shot("7_root", 60)
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		_a.spawn_timer = 0
		await physics_frame


func _shot(what: String, ticks: int) -> void:
	await _wait(ticks)
	var t: Tomb = _a.tomb
	var all: Array = t.pack.map(func(h: HereticSim) -> String: return "%s %d hp at %s" % [h.kind, h.hp, (h.pos - _main.player.sim_position).round()])
	print("FILM turn %d %s: %s; root %s; bursts hurt %d; says %s" % [Tomb.turn_of(_main.world_progress()), what, ", ".join(all),
		"none" if t.root == null else "%d hp at %s" % [t.root.hp, (t.root.pos - _main.player.sim_position).round()], _a.stat("burst_foes"), _main.hud._note_texts])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/tomb%d_%s_%s.png" % [_out, Tomb.turn_of(_main.world_progress()), "new" if DungeonSet.of(_main.player.data.size).wide else "old", what])
