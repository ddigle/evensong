extends SceneTree
## ● R131 in a session, --look=ma: four knives stand before the host and the guest, then both go down into the dungeon and come up again. For list.txt, two lines that
## start together. OUT/<host | guest>_<first | again>.png: the same one looks the same in all four. The lines "FILM <who> <when>" say who is shown by which sheet
## ("small": his small body, where there is no sheet), and are alike but for <who> and <when> ("bad": not four of them, or not as at first).
const FIELD: Vector2i = Vector2i(60, 76)
var _blind: bool = false
var _main: Main
var _who: String = "host"
var _seen: PackedStringArray = []


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "guest"
	if View3D.live == null:
		_main.add_child(View3D.new(_main))
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(150)
	if _who == "host":
		_stand()
		var a: Arena = _main.arena_here()
		a.heretics.clear()
		for i: int in 4:
			a.spawn_heretic(Arena.spawn_feet(FIELD) + MapCam.now.on_map(Vector2(-66 + 44 * i, -56)))
		_hold()
	await _wait(120)
	await _look("first")
	await _go_to(Config.MAP_DUNGEON)
	await _wait(60)
	await _go_to(Config.MAP_SURFACE)
	if _who == "host":
		_stand()
		_hold()
	await _wait(120)
	await _look("again")
	await _wait(120)
	print("FILM %s done bad_messages=%d" % [_who, _main.net.bad_messages])
	quit()


## The host: they stand where they are.
func _hold() -> void:
	for h: HereticSim in _main.arena_here().heretics:
		h.stun_ticks = 900


func _stand() -> void:
	var at: Vector2 = Arena.spawn_feet(FIELD)
	for slot: int in _main.net.slots():
		_main.net.members[slot].player.teleport(at)
		at += MapCam.now.on_map(Vector2(26, 0))


## Both to `map`, the host first.
func _go_to(map: int) -> void:
	if _who == "host":
		_main.net.host.move_to_map(_main.net.local, map)
		await _wait(120)
		for slot: int in _main.net.slots():
			if _main.net.members[slot] != _main.net.local:
				_main.net.host.move_to_map(_main.net.members[slot], map)
	while _main.current_map != map:
		await physics_frame
	await _wait(60)


func _look(when: String) -> void:
	var out: PackedStringArray = []
	var view: CombatView = _main._combat_view_of(_main.current_map) if _main.net.client == null else _main.net.client.combat_view
	var by_id: Dictionary[int, Heretic] = view.heretics
	var ids: Array[int] = by_id.keys()
	ids.sort()
	for id: int in ids:
		var tall: TallFoe = by_id[id].tall
		out.append("%d %s" % [id, "small" if tall == null else str(TallSheet._known.find_key(tall.sheet))])
	print("FILM %s %s: %s%s" % [_who, when, ", ".join(out), " bad" if out.size() != 4 or not _seen.is_empty() and out != _seen else ""])
	_seen = out
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _who, when])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
