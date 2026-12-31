extends SceneTree
## Films the village's bell tower (Belfry) in a session, on the host's screen and on a guest's at the same time. For list.txt, two lines that start together:
##   script|film.gd|--host=24662 --net-start=1 --class=paladin --village=oak --seed=8 --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24662 --class=archer --bot=wait:99999
## The site is staked out; the guest hands the farmer's logs over and both see it; the dawn builds a stage and both are told; it stands, and as the evening
## begins it rings for both. Pictures: OUT/<host | guest>_<n>_<what>.png.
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
	var foot: Vector2 = Belfry.foot(_main.world.data)
	if _who == "host":
		_clock(NOON)
		_set_tower(Belfry.SIXTEEN)
		for id: StringName in VillagerTalk.IDS:
			_main.world_progress().serve(id)
		for slot: int in _main.net.slots():
			var m: NetMember = _main.net.members[slot]
			m.player.inventory.add(&"log", 30)
			m.inventory_dirty = true
		_place(foot + Vector2(0.0, 40.0))
	await _until(func() -> bool: return Belfry.stage(_p()) == 1 and Village.raised(_main.world.data, Belfry.PLOT) and _main.player.inventory.count_of(&"log") >= 30)
	await _wait(150)
	await _shot("staked_out")
	if _who == "host":  # to the farmer: what is brought flies to him from who stands near
		await _wait(60)
		_place(_farmer() + Vector2(0.0, 24.0))
	else:
		await _until(func() -> bool: return _main.player.position.distance_to(_farmer()) < Main.BROUGHT_PX / 2.0)
		await _wait(30)
		_main.talk_to(&"farmer")
		await _wait(60)
		_main.talk_to(&"farmer")
	await _until(func() -> bool: return Belfry.given(_p(), &"farmer"))
	await _wait(12)
	await _shot("given")
	if _who == "host":
		await _wait(60)
		_place(foot + Vector2(0.0, 40.0))
	await _until(func() -> bool: return _main.player.position.distance_to(foot) < 80.0)
	await _wait(90)
	await _shot("lies_there")
	if _who == "host":
		_set_tower(Belfry.SIXTEEN + 15)
		await _wait(30)
		_clock(DayClock.cycle() - 60)
	await _until(func() -> bool: return Array(_main.hud._note_texts).has(NamesKo.tower_dawn(2, Vector2.ZERO)))
	await _wait(20)
	await _shot("a_stage_further")
	if _who == "host":
		await _wait(60)
		_set_tower((Belfry.STAGES + 1) * Belfry.SIXTEEN)
		_clock(Config.DAY_TICKS - Config.DUSK_TICKS - 120)
	await _until(func() -> bool: return _main._tolls > 0)
	await _wait(Belfry.TOLL_TICKS)
	await _shot("it_rings")
	print("FILM %s done bad=%d" % [_who, _main.net.bad_messages])
	await _wait(240)
	quit()


func _p() -> WorldProgress:
	return _main.world_progress()


func _farmer() -> Vector2:
	for v: VillagerView in _main.folk.views:
		if v.id == &"farmer":
			return v.position
	return Vector2.INF


## Both beside each other round `at`, on the host.
func _place(at: Vector2) -> void:
	for slot: int in _main.net.slots():
		var m: NetMember = _main.net.members[slot]
		m.player.teleport(at + Vector2(-20.0 if m == _main.net.local else 20.0, 0.0))


func _set_tower(n: int) -> void:
	_p().tales[Belfry.KEY] = n
	_p().revision += 1


## The clock at `ticks` on the host, and the guest told of it.
func _clock(ticks: int) -> void:
	_main.day_clock.set_ticks(ticks)
	_main.net.host._phase_sent = -1


func _shot(what: String) -> void:
	_n += 1
	var far: PackedInt32Array = []
	for q: Player in _main.players_on(Config.MAP_SURFACE):
		far.append(roundi(q.position.distance_to(_farmer())))
	print("FILM %s_%d_%s: day=%d tower=%d logs=%d tolls=%d farmer=%s px off notes=%s says=%s" % [_who, _n, what, _p().day, _p().tale(Belfry.KEY), _main.player.inventory.count_of(&"log"), _main._tolls, far,
		_main.hud._note_texts, _main.folk.views.filter(func(v: VillagerView) -> bool: return v.bubble.talking()).map(func(v: VillagerView) -> String: return v.bubble.words)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%d_%s.png" % [_out, _who, _n, what])


func _until(there: Callable) -> void:
	for i: int in 1500:
		if there.call():
			return
		await physics_frame
	print("FILM %s waited in vain after %d" % [_who, _n])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
