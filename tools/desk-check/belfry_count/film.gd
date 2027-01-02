extends SceneTree
## Films how the row counts a share of the bell tower (Main._tower_says) in a session, on the host's screen and a guest's at the same time: list.txt's two
## lines start together. Both wear silver, so that the row has nothing else to say, and both heard the farmer and the miller. The guest has the more logs: the
## row counts them, and the note the planks that come in; then the host hands the farmer's logs over, and the guest's row goes on to the planks.
## Pictures: OUT/<host | guest>_<n>_<what>.png.
const NOON: int = 9000

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _who: String = "host"
var _n: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "guest"
	while _main.net.slots().size() < 2 or _main.world_progress() == null:
		await physics_frame
	await _wait(120)
	if _who == "host":
		_main.day_clock.set_ticks(NOON)
		_main.net.host._phase_sent = -1
		_p().tales[Belfry.KEY] = Belfry.SIXTEEN
		for id: StringName in VillagerTalk.IDS:
			_p().serve(id)
		for slot: int in _main.net.slots():
			var m: NetMember = _main.net.members[slot]
			for item: StringName in [Vow.silver(m.player.class_id()), &"armor_t2", &"hat_t2"] as Array[StringName]:
				m.player.inventory.add(item, 1)
			_add(m, &"log", 30 if m == _main.net.local else 11)
	await _until(func() -> bool: return Belfry.stage(_p()) == 1 and _main.player.inventory.count_of(&"log") >= 11)
	await _wait(60)
	if _who == "host":
		_place(_at(&"miller"))
	await _until(func() -> bool: return _main.player.position.distance_to(_at(&"miller")) < 60.0)
	await _wait(30)
	_main.talk_to(&"miller")
	await _wait(90)
	_main.talk_to(&"miller")
	await _wait(_mine(900, 90))
	if _who == "host":
		_place(_at(&"farmer"))
	await _until(func() -> bool: return _main.player.position.distance_to(_at(&"farmer")) < 60.0)
	await _wait(30)
	_main.talk_to(&"farmer")
	await _wait(Main.TOWER_ROW_AFTER + 60)
	await _shot("counts")
	await _wait(_mine(900, 0))
	if _who == "host":
		_add(_guest(), &"planks", 6)
	else:
		await _until(func() -> bool: return _main.player.inventory.count_of(&"planks") == 6)
		await _wait(30)
		await _shot("planks_come")
	await _wait(_mine(600, 60))
	if _who == "host":
		_add(_guest(), &"log", 1)
	else:
		await _until(func() -> bool: return _main.player.inventory.count_of(&"log") == 12)
		await _wait(30)
		await _shot("one_more_log")
	await _wait(_mine(600, 30))
	if _who == "host":
		_main.talk_to(&"farmer")
	await _until(func() -> bool: return Belfry.given(_p(), &"farmer"))
	await _wait(45)
	await _shot("host_gave")
	print("FILM %s done bad=%d" % [_who, _main.net.bad_messages])
	await _wait(240)
	quit()


func _p() -> WorldProgress:
	return _main.world_progress()


func _at(id: StringName) -> Vector2:
	for v: VillagerView in _main.folk.views:
		if v.id == id:
			return v.position
	return Vector2.INF


func _guest() -> NetMember:
	for slot: int in _main.net.slots():
		if _main.net.members[slot] != _main.net.local:
			return _main.net.members[slot]
	return null


func _add(m: NetMember, item: StringName, n: int) -> void:
	m.player.inventory.add(item, n)
	m.inventory_dirty = true


## Both beside each other below `at`, on the host.
func _place(at: Vector2) -> void:
	for slot: int in _main.net.slots():
		var m: NetMember = _main.net.members[slot]
		m.player.teleport(at + Vector2(-14.0 if m == _main.net.local else 14.0, 22.0))


func _shot(what: String) -> void:
	_n += 1
	print("FILM %s_%d_%s: row=%s notes=%s logs=%d planks=%d tower=%d" % [_who, _n, what, _main.hud.next_step, _main.hud._note_texts, _main.player.inventory.count_of(&"log"),
		_main.player.inventory.count_of(&"planks"), _p().tale(Belfry.KEY)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%d_%s.png" % [_out, _who, _n, what])


## The host waits `host` ticks, the guest `guest`: in two windows the guest sets out late, and has to be there before the host goes on (총괄, filmed so).
func _mine(host: int, guest: int) -> int:
	return host if _who == "host" else guest


func _until(ok: Callable) -> void:
	for i: int in 3600:
		if ok.call():
			return
		await physics_frame
	print("FILM %s waited in vain after picture %d" % [_who, _n])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
