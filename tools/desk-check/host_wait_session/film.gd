extends SceneTree
## The line a guest reads while the host's game stands still (HostWait). For list.txt, two lines that start together. Three knives come at the two, and
## the host's game stands still for STILL_MS: OUT/guest_<fight | waits | walks | bag | back>.png are the fight before, the line (the foes stand as they
## were last told), the guest gone a little down meanwhile, the line over his open bag, and the fight going on. The lines "FILM guest" say where he and the
## knives stand in each, and "bad" when the line is not there as it should be.
const FIELD: Vector2i = Vector2i(60, 76)
const STILL_MS: int = 7000
var _blind: bool = false
var _main: Main
var _who: String = "host"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "guest"
	while _main.net.slots().size() < 2 or _main.net.bots.bot == null:
		await physics_frame
	if _who == "host":
		await _host()
	else:
		await _guest()
	print("FILM %s done" % _who)
	quit()


func _host() -> void:
	await _wait(240)  # his first pictures are drawn by then
	var at: Vector2 = Arena.spawn_feet(FIELD)
	for slot: int in _main.net.slots():
		_main.net.members[slot].player.teleport(at)
		at += MapCam.now.on_map(Vector2(26, 0))
	var a: Arena = _main.arena_here()
	a.heretics.clear()
	for i: int in 3:
		a.spawn_heretic(Arena.spawn_feet(FIELD) + MapCam.now.on_map(Vector2(-50 + 60 * i, -84)))
	await _wait(75)
	_main.net.stall_after_tick(STILL_MS)
	await _wait(420)


func _guest() -> void:
	var c: SessionClient = _main.net.client
	while c.combat_view == null or c.combat_view.heretics.is_empty():
		await physics_frame
	await _wait(60)
	await _look("fight", false)
	while not c.waits():
		await physics_frame
	await _wait(6)
	await _look("waits", true)
	_main.net.bots.bot.parse("move:0,1,30;wait:99999")
	await _wait(36)
	await _look("walks", true)
	_main.hud.toggle_open()
	await _wait(6)
	await _look("bag", true)
	_main.hud.toggle_open()
	while c.waits():
		await physics_frame
	await _wait(30)
	await _look("back", false)


func _look(when: String, told: bool) -> void:
	var out: PackedStringArray = []
	var by_id: Dictionary[int, Heretic] = _main.net.client.combat_view.heretics
	for id: int in by_id:
		out.append("%d,%d" % [roundi(by_id[id].position.x), roundi(by_id[id].position.y)])
	var at: Vector2 = _main.player.sim_position
	print("FILM guest %s: he %d,%d hp %d, knives %s%s" % [when, roundi(at.x), roundi(at.y), _main.player.vitals.hp, " ".join(out),
		"" if _main.hud.host_wait.visible == told else " bad"])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/guest_%s.png" % [OS.get_environment("OUT"), when])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
