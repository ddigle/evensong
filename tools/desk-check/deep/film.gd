extends SceneTree
## The two fights of the second dungeon that come at one from all sides (Ambush, Roamers), one a line (--film=<word>). Pictures: OUT/<word>_<n>_<what>.png; a
## line of words with each on stdout: who is there, on which side of him, how many see him, what the screen says.
##   ambush   the room of --test-room=ambush2: the roots as they come up, the first seven at him, all of them.
##   pack     the pack comes upon somebody in the open: as the leader howls, as those it called come from the other side, both at him.
const VIEW: Vector2 = Vector2(240, 135)

var _out: String = ""
var _film: String = ""
var _blind: bool = false
var _main: Main
var _a: Arena
var _n: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--film="):
			_film = arg.get_slice("=", 1)
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.player.local_input = false
	if _main.current_map != Config.MAP_DUNGEON2:
		_main.travel(Config.MAP_DUNGEON2)
	_main.ensure_combat(Config.MAP_DUNGEON2)
	_a = _main.arenas[Config.MAP_DUNGEON2]
	_a.spawning = true  # both come only where things come by themselves; _wait keeps those away
	match _film:
		"ambush":
			await _ambush()
		"pack":
			await _pack()
		_:
			print("FILM there is no --film=%s" % _film)
	quit()


func _ambush() -> void:
	for i: int in 20 * 60:
		await _wait(1)
		if not _a.ambush.came.is_empty():
			break
	await _shot("roots", 6)
	await _shot("first", 80)
	for i: int in 20 * 60:
		await _wait(1)
		if not _a.ambush.under_way():
			break
	await _shot("all", 60)
	await _shot("later", 90)


func _pack() -> void:
	_a.ambush = null
	var r: Roamers = _a.roamers
	r.wait = 1
	_a.elite_rest = 0
	for i: int in 90 * 60:
		await _wait(1)
		if r.lead != null and r.lead.march.size() > 6:
			break
	if r.lead == null or r.lead.march.size() <= 6:
		print("FILM no pack on its way")
		return
	_main.player.teleport(r.lead.march[6])
	for i: int in 20 * 60:
		await _wait(1)
		if r._call_in > 0:
			break
	await _shot("howls", 8)
	for i: int in 10 * 60:
		await _wait(1)
		if not r.called.is_empty():
			break
	await _shot("behind", 40)
	await _shot("both", 60)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		_a.spawn_timer = 0
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _shot(what: String, ticks: int) -> void:
	await _wait(ticks)
	var me: Vector2 = _main.player.sim_position
	var there: PackedStringArray = []
	var after: int = 0
	var seen: int = 0
	for h: HereticSim in _a.heretics:
		if h.alive():
			var off: Vector2 = h.pos - me
			after += int(h.has_target)
			seen += int(absf(off.x) <= VIEW.x and absf(off.y) <= VIEW.y)
			there.append("%s%s %d,%d" % [h.kind, "*" if h.elite else "", roundi(off.x), roundi(off.y)])
	print("FILM %s_%d %s: %d there, %d in the picture, %d after him, notes %s | %s" % [_film, _n, what, there.size(), seen, after, ", ".join(_main.hud._note_texts), "; ".join(there)])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%d_%s.png" % [_out, _film, _n, what])
	_n += 1
