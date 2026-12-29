extends SceneTree
## Films a cleric's window getting the fallen host up from afar (● R116), on both screens. For list.txt, two lines that start together:
##   script|film.gd|--host=24656 --net-start=1 --class=paladin --test-choice --test-no-spawns --test-no-creatures --weather=clear --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24656 --class=cleric --weather=clear --bot=wait:99999
## The host lies 5 tiles from the cleric. Pictures, OUT/<host | client>_raise_<what>.png: "gold" her ring round him, "grey" the same while he has not
## that long left (hers alone: the host's show him lying), then the ticks since the cast: his bar fills, at 180 he gets up. Written at the end
## (together/film.gd).
const AT: PackedInt32Array = [30, 90, 150, 178, 184, 200, 230]
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"
var _kept: Dictionary[String, Image] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "client"
	while _main.net.slots().size() < 2 or _main.net.bots.bot == null:
		await physics_frame
	await _wait(120)
	var fallen: Player = _main.player
	for slot: int in _main.net.slots():
		if _main.net.members[slot].player.class_id() == "paladin":
			fallen = _main.net.members[slot].player
	if _who == "host":
		_lie_by(_cleric())
	else:
		_main.net.bots.bot.parse("choose:2;wait:99999")
	while fallen.vitals.life != Vitals.Life.DOWN:
		await physics_frame
	await _wait(60)
	var over: Vector2i = Vector2i((fallen.sim_position / Config.TILE).floor())
	if _who == "client":
		_main.net.bots.bot.parse("aimat:%d,%d;wait:99999" % [over.x, over.y])
	await _wait(60)
	await _shot("gold")
	await _wait(30)  # the client's picture is a few ticks behind
	if _who == "host":
		fallen.vitals.life_ticks = Config.DOWN_TICKS - 170
	await _wait(60)
	await _shot("grey")
	await _wait(30)
	if _who == "host":
		fallen.vitals.life_ticks = 300
	await _wait(60)
	if _who == "client":
		_main.net.bots.bot.parse("aimat:%d,%d;wait:4;skill:3;wait:99999" % [over.x, over.y])
	var c: ChoiceCasts.Cast = null
	for i: int in 240:
		if c == null and not _main.arena_here().casts.list.is_empty():
			c = _main.arena_here().casts.list[0]
		if c == null:
			await physics_frame
	if c != null:
		for at: int in AT:
			while c.age < at and _main.arena_here().casts.list.has(c):
				await physics_frame
			await _shot(str(at))
	print("FILM %s done%s" % [_who, "" if c != null else ": nothing was cast"])
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	await _wait(60)
	quit()


func _cleric() -> Player:
	for slot: int in _main.net.slots():
		if _main.net.members[slot].player.class_id() == "cleric":
			return _main.net.members[slot].player
	return null


## The host falls on open ground 5 tiles from `her`.
func _lie_by(her: Player) -> void:
	for i: int in 16:
		var at: Vector2 = her.sim_position + Vector2.from_angle(PI + 0.55 + i * TAU / 16.0) * 80.0  # bare ground first: flowers hide the ring
		if _main.player.vitals.alive() and Movement.can_stand(her.data, at) and Combat.ground_clear(her.data, her.sim_position, at):
			_main.player.teleport(at)
			_main.player.take_hit(Config.PLAYER_HP_MAX * 2)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	var said: Array[String] = []
	for slot: int in _main.net.slots():
		var v: Vitals = _main.net.members[slot].player.vitals
		said.append("%s hp %d" % [Vitals.Life.keys()[v.life], v.hp])
	print("FILM %s_raise_%s: %s, ring %s dim %s, alone %s light %.2f" % [_who, what, said, _main.raise_mark.visible, _main.raise_mark.dim, _main.hud.down_alone, _main.hud.raising])
	if not _blind:
		await RenderingServer.frame_post_draw
		_kept["%s_raise_%s" % [_who, what]] = root.get_texture().get_image()
