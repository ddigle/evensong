extends SceneTree
## --look=ma --test-room=ambush2: the footprints an ambush of the second dungeon leaves (MoreRing3D): with him on them as they come, whole, half gone, then stepped on
## with the friend outside the room (they stay as they were, and it is said why), nearly gone, stepped on with both inside: waiting till the elites have rested, the wave on its way, and
## with the silver of the wave that was called on them. At the end a root's spit that bursts a bloated one, and what is said of it.
## OUT/<on | open | half | apart | last | waits_1..3 | comes | silver | spit>.png.
var _out: String = ""
var _blind: bool = false
var _kept: Dictionary[String, Image] = {}  # written at the end: writing one holds the game up, and the ticks it owes then run all at once
var _main: Main
var _stands: Vector2 = Vector2.INF
var _friend: Vector2 = Vector2.INF


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	if View3D.live == null:
		_main.add_child(View3D.new(_main))
	while View3D.live == null or _main.arena_here() == null or _main.arena_here().ambush == null:
		await process_frame
	var a: Arena = _main.arena_here()
	var middle: Vector2 = Arena.spawn_feet(a.ambush.places[0].floor.get_center())
	_stands = middle
	_main.add_ally("archer", false)  # not by --test-ally: that one stays above ground
	_friend = middle + MapCam.now.on_map(Vector2(40.0, 24.0))
	await _beat(a)
	await _wait(a, 40)
	await _shot("on", a)
	var aside: Vector2 = middle + MapCam.now.on_map(Vector2(-44.0, 10.0))
	_stands = aside
	var due: Dictionary[String, float] = {"open": 0.93, "half": 0.5, "apart": 0.4, "last": 0.1}
	for what: String in due:
		while a.ambush.ring == Ambush.Ring.OPEN and a.ambush.ring_left > Config.AMBUSH_MORE_TICKS * due[what]:
			await _wait(a, 1)
		if what == "apart":
			_friend = DungeonGen.arrival_point(a.data)
			_stands = middle + Vector2(0.0, 4.0)
			await _wait(a, 30)
		await _shot(what, a)
		if what == "apart":
			_stands = aside
			_friend = middle + MapCam.now.on_map(Vector2(40.0, 24.0))
	a.elite_rest = Config.AMBUSH_WARN_TICKS + 120
	_stands = middle + Vector2(0.0, 4.0)
	await _wait(a, 30)
	for i: int in 3:
		await _shot("waits_%d" % (i + 1), a)
		await _wait(a, 9)
	while a.ambush.ring == Ambush.Ring.PROMISED:
		await _wait(a, 1)
	await _wait(a, 30)
	await _shot("comes", a)
	_stands = middle + MapCam.now.on_map(Vector2(-44.0, 10.0))
	await _beat(a)
	await _wait(a, 60)
	await _shot("silver", a)
	await _spit(a, middle)
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	print("FILM done")
	quit()


## A root spits at him with a bloated one between them.
func _spit(a: Arena, middle: Vector2) -> void:
	a.heretics.clear()
	_stands = middle + MapCam.now.on_map(Vector2(60.0, 20.0))
	_friend = middle + MapCam.now.on_map(Vector2(72.0, 46.0))  # farther from it than he is
	var root_at: HereticSim = a.spawn_heretic(middle + MapCam.now.on_map(Vector2(-60.0, -20.0)), HereticSim.ROOT)
	var belly: HereticSim = a.spawn_heretic((root_at.pos + _stands) / 2.0, HereticSim.BLOATED)
	a.stun_heretic(belly, 100000)
	for i: int in 600:
		await _wait(a, 1)
		if not belly.alive():
			break
	await _wait(a, 8)
	await _shot("spit", a)


## Everybody who comes falls as he comes, till it is over.
func _beat(a: Arena) -> void:
	var was: int = a.ambush.beaten
	for i: int in 60 * 60:
		for h: HereticSim in a.ambush.came:
			if h.alive():
				a.hit_heretic(h, 9999, _main.player.get_instance_id())
		a.pools.clear()
		await _wait(a, 1)
		if a.ambush.beaten > was:
			return
	print("FILM it never came")


## So many ticks on; nobody is hurt or moved.
func _wait(_a: Arena, ticks: int) -> void:
	for i: int in ticks:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		_main.player.vitals.invuln_ticks = 6
		if _main.player.sim_position.distance_to(_stands) > 1.0:
			_main.player.teleport(_stands)
		for p: Player in _main.allies:
			p.vitals.hp = Config.PLAYER_HP_MAX
			p.vitals.invuln_ticks = 6
			if p.sim_position.distance_to(_friend) > 1.0:
				p.teleport(_friend)
		await physics_frame


func _shot(name: String, a: Arena) -> void:
	await process_frame
	print("FILM %s ring %d, left %.2f, seen %.2f, drops %d, here %d, the friend %.0f px off, says %s" % [name, a.ambush.ring, _main.ambush_ring.left(_main.ticks_run()), View3D.live.more_ring.there, a.data.drops.size(),
		_main.players_on(Config.MAP_DUNGEON2).size(), _main.allies[0].sim_position.distance_to(_main.player.sim_position), _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	_kept[name] = root.get_texture().get_image()
