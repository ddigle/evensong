extends SceneTree
## --look=ma --test-room=ambush2: the footprints an ambush of the second dungeon leaves (MoreRing3D): with him on them as they come, whole, half gone and nearly gone, then stepped on and
## waiting, and with the silver of the wave that was called on them.
## OUT/<on | open | half | last | waits_1..3 | silver>.png.
var _out: String = ""
var _blind: bool = false
var _kept: Dictionary[String, Image] = {}  # written at the end: writing one holds the game up, and the ticks it owes then run all at once
var _main: Main
var _stands: Vector2 = Vector2.INF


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
	await _beat(a)
	await _wait(a, 40)
	await _shot("on", a)
	_stands = middle + MapCam.now.on_map(Vector2(-44.0, 10.0))
	for due: Array in [["open", 0.93], ["half", 0.5], ["last", 0.1]] as Array[Array]:
		while a.ambush.ring == Ambush.Ring.OPEN and a.ambush.ring_left > Config.AMBUSH_MORE_TICKS * float(due[1]):
			await _wait(a, 1)
		await _shot(str(due[0]), a)
	a.elite_rest = Config.AMBUSH_WARN_TICKS + 120
	_stands = middle + Vector2(0.0, 4.0)
	await _wait(a, 30)
	for i: int in 3:
		await _shot("waits_%d" % (i + 1), a)
		await _wait(a, 9)
	_stands = middle + MapCam.now.on_map(Vector2(-44.0, 10.0))
	await _beat(a)
	await _wait(a, 60)
	await _shot("silver", a)
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	print("FILM done")
	quit()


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
		await physics_frame


func _shot(name: String, a: Arena) -> void:
	await process_frame
	print("FILM %s ring %d, left %.2f, seen %.2f, drops %d" % [name, a.ambush.ring, _main.ambush_ring.left(_main.ticks_run()), View3D.live.more_ring.there, a.data.drops.size()])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	_kept[name] = root.get_texture().get_image()
