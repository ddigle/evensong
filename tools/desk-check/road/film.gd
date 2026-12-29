extends SceneTree
## Films the pilgrim's night in a session, on the host's screen and on a guest's at the same time. For list.txt, two lines that start together:
##   script|film.gd|--host=24671 --net-start=1 --class=paladin --map=new --seed=8 --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24671 --class=archer --weather=clear --bot=wait:99999
## The morning he is due (what both are told), his road lit, his walk in, him by the altar, what he leaves at dawn, and what four nights later, by the same lamps. Each picture is of the same tick of
## the day on both (the clock is put forward to the next part: the guest is told twice that a day broke). Pictures: OUT/<host | guest>_<what>.png; the FILM lines say where he stands on each.
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "guest"
	while _main.net.slots().size() < 2 or _main.folk == null or _main.world_progress() == null:
		await physics_frame
	await _wait(120)
	if _who == "host":
		await _wait(300)  # a guest's window comes up some seconds later
		_main.day_clock.pinned = false
		_main.world_progress().day = PilgrimRoad.FIRST_DAY - 1
		_main.world_progress().revision += 1
		_clock(DayClock.cycle() - 120)
	while _main.world_progress().day < PilgrimRoad.FIRST_DAY:
		await physics_frame
	await _until(120)
	await _shot("1_morning")
	if _who == "host":
		var d: WorldData = _main.world.data
		for p: PilgrimRoad.Post in PilgrimRoad.wanted(PilgrimRoad.posts(d)):
			_main.net.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, PilgrimRoad.spot(d, p), WorldData.PLACEABLE_LANTERN), Config.MAP_SURFACE)
		await _wait(300)
		_clock(Pilgrim.SETS_OUT - 60)
		await _wait(120)
		_stand(_main.pilgrim.spot(d, Pilgrim.SETS_OUT + 480).pos)
	for i: int in 3:
		await _until(Pilgrim.SETS_OUT + 300 + 180 * i)
		await _shot("2_walks_%d" % i)
	if _who == "host":
		await _wait(240)
		_stand(_main.pilgrim.way[-1])
		_clock(Pilgrim.LEAVES - 240)
	await _until(Pilgrim.LEAVES - 60)
	await _shot("3_by_the_altar")
	await _until(Pilgrim.LEAVES + 60)
	await _shot("4_left")
	await _until(Pilgrim.LEAVES + 150)  # past Main.THANKS_LATE_TICKS on both: nothing more is said of it
	await _shot("4_later")
	if _who == "host":
		await _wait(240)
	if _who == "host":  # four days on: every lamp is thanked for
		_main.world_progress().day = PilgrimRoad.FIRST_DAY + PilgrimRoad.COMES_EVERY
		_main.world_progress().revision += 1
		_clock(Pilgrim.SETS_OUT - 60)
		await _wait(180)
		_clock(Pilgrim.LEAVES - 240)
	while _main.world_progress().day < PilgrimRoad.FIRST_DAY + PilgrimRoad.COMES_EVERY:
		await physics_frame
	await _until(Pilgrim.LEAVES + 90)
	await _shot("5_left_silver")
	print("FILM %s done road=%x lantern=%s" % [_who, _main.world_progress().road, NamesKo.item_note(Building.LANTERN)])
	await _wait(60)
	quit()


## The host's clock, and the guest told of it.
func _clock(ticks: int) -> void:
	_main.day_clock.set_ticks(ticks)
	_main.net.host._phase_sent = -1


## Both players two tiles from `at`, one to each side.
func _stand(at: Vector2) -> void:
	var side: int = -1
	for slot: int in _main.net.slots():
		var p: Player = _main.net.members[slot].player
		for off: Vector2 in [Vector2(36 * side, 8), Vector2(20 * side, 24), Vector2(20 * side, -24), Vector2(0, 40)] as Array[Vector2]:
			if Movement.can_stand(_main.world.data, at + off):
				p.teleport(at + off)
				break
		side = 1


func _until(ticks: int) -> void:
	while _main.day_clock.ticks < ticks or _main.day_clock.ticks > ticks + 3000:
		await physics_frame


func _shot(what: String) -> void:
	var v: PilgrimView = _main.pilgrim.view
	var near: Array[WorldData.Drop] = _main.world.data.drops.values().filter(func(x: WorldData.Drop) -> bool: return Element.CRYSTALS.has(x.item) or x.item == ItemDB.MONEY)
	print("FILM %s %s tick=%d day=%d from=%d at=%s left=%s notes=%s" % [_who, what, _main.day_clock.ticks, _main.world_progress().day, _main.pilgrim.set_out(),
		_main.pilgrim.spot(_main.world.data, _main.day_clock.ticks).pos.round() if is_instance_valid(v) else Vector2.INF,
		near.map(func(x: WorldData.Drop) -> String: return "%s x%d" % [x.item, x.count]), _main.hud._note_texts])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _who, what])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
