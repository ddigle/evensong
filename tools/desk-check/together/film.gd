extends SceneTree
## Films the choice skills (key 3) in a session, on the host's screen and on a client's at the same time. For list.txt, two lines that start together:
##   script|film.gd|--host=24655 --net-start=1 --class=miner --test-choice --test-no-spawns --test-no-creatures --weather=clear --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24655 --class=paladin --weather=clear --bot=wait:99999
## Each plays both of its class's skills in turn, the host first, on foes that stand still by the altar (the host puts them there).
## Pictures: OUT/<host | client>_<skill>_<ticks since it was cast here>.png: the same skill at the same tick should look the same on both.
## They are kept in memory and written once the turn is over: a client that stands still for a file's time finds the host's clock further on than
## its own pictures have played (300 ms: 65 ticks old, 38 of them drawn).
const AT: PackedInt32Array = [12, 28, 36, 60, 120, 176, 190]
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
	var turn: int = 0
	for n: int in [1, 2]:
		for who: String in ["host", "client"]:
			turn += 1
			await _turn(n, who)
	print("FILM %s done, %d turns" % [_who, turn])
	await _wait(60)
	quit()


## The `n`-th choice skill of the class of `who`: chosen, cast at the foes south of him, and filmed here whoever cast it.
func _turn(n: int, who: String) -> void:
	var feet: Vector2 = _main.player.sim_position
	if who == _who:
		_main.net.bots.bot.parse("choose:%d;wait:40;aimat:%d,%d;wait:4;skill:3;wait:20;aim:off;wait:99999" % [n, floori(feet.x / Config.TILE), floori(feet.y / Config.TILE) + 2])
	if _who == "host":
		_foes(who)
	var c: ChoiceCasts.Cast = null
	for i: int in 240:
		var here: Arena = _main.arena_here()
		if here != null and not here.casts.list.is_empty():
			c = here.casts.list[0]
			break
		await physics_frame
	if c == null:
		print("FILM %s: nothing cast in %s's turn %d" % [_who, who, n])
		return
	var next: int = 0
	while _main.arena_here().casts.list.has(c):
		if next < AT.size() and c.age >= AT[next]:
			next += 1
			await _shot("%s_%s_%d" % [_who, c.skill, AT[next - 1]], c)
		await physics_frame
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	_kept.clear()
	await _wait(60)
	if _who == "host":
		for slot: int in _main.net.slots():
			_main.net.members[slot].player.skills.start_cooldown(Skills.Slot.CHOICE, 0)
	await _wait(60)


## Three foes that stand, where the skill of `who` goes.
func _foes(who: String) -> void:
	var a: Arena = _main.arena_here()
	a.heretics.clear()
	for slot: int in _main.net.slots():
		var m: NetMember = _main.net.members[slot]
		if (m == _main.net.local) == (who == "host"):
			for off: Vector2 in [Vector2(0, 30), Vector2(-14, 40), Vector2(12, 48)] as Array[Vector2]:
				a.spawn_heretic(m.player.sim_position + off, HereticSim.KNIFE, true).stun_ticks = 900


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(name: String, c: ChoiceCasts.Cast) -> void:
	print("FILM %s: age %d, done %d of %d, met %d" % [name, c.age, c.done, c.spots.size(), c.met.size()])
	if not _blind:
		await RenderingServer.frame_post_draw
		_kept[name] = root.get_texture().get_image()
