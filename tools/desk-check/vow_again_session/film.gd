extends SceneTree
## Films a broken vow taken again by the boss's door in a session (docs/design/gear-late.md "나"), on the host's screen and on a guest's at the same time. Both broke
## theirs and the leader lies dead. First the host presses F twice: he stands there again, and the guest hears it and may pay for his own. The host kills him, and
## then the guest presses twice, the host hears it. For list.txt, two lines that start together:
##   script|film.gd|--host=24741 --net-start=1 --class=paladin --test-no-spawns --test-no-creatures --weather=clear --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24741 --class=archer --weather=clear --bot=wait:99999
## Pictures: OUT/host_again_<door | offer | called | friend>.png, OUT/guest_again_<door | friend | offer | called>.png
const VOW: StringName = &"few_wounds"
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _who: String = "host"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "guest"
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(120)
	if _who == "host":
		await _host()
	else:
		await _guest()
	quit()


func _host() -> void:
	var h: SessionHost = _main.net.host
	var f: BossFight = h.boss_fight()
	h.world_progress().defeat_boss()
	f.sim.hp = 0
	f.sim.state = BossSim.State.DEAD
	f.sim.state_ticks = NetProtocol.boss_death_ticks()
	await _wait(60)  # the guest hears that he fell before he goes down there, as in a game
	var at: Array[Vector2i] = _by_the_door(f)
	for slot: int in _main.net.slots():
		var m: NetMember = _main.net.members[slot]
		h.move_to_map(m, Config.MAP_DUNGEON)
		m.player.teleport(Arena.spawn_feet(at[0 if m == _main.net.local else 1]))
		m.player.inventory.add(ItemDB.MONEY, 50)
		m.inventory_dirty = true
	_main.camera.follow()
	_breaks()
	await _until(func() -> bool: return _main._vow_again())
	await _shot("door", 500)
	_main.pick_up()
	await _shot("offer", 40)
	_main.pick_up()
	await _until(func() -> bool: return f.called)
	await _shot("called", 40)
	await _wait(400)
	f.wake(h.players_on(Config.MAP_DUNGEON))
	f.hit(f.sim.hp, _main.player.get_instance_id())
	await _wait(60)
	await _until(func() -> bool: return f.called)
	await _shot("friend", 40)
	await _wait(200)


func _guest() -> void:
	await _until(func() -> bool: return _main.current_map == Config.MAP_DUNGEON and _main.boss_fight() != null)
	_breaks()
	await _until(func() -> bool: return _main._vow_again())
	await _shot("door", 60)
	await _until(func() -> bool: return _main.boss_fight().called)
	await _shot("friend", 40)
	await _until(func() -> bool: return not _main.boss_fight().called and _main._vow_again())
	_main.pick_up()
	await _shot("offer", 40)
	_main.pick_up()
	await _until(func() -> bool: return _main.vow.taken == VOW)
	await _shot("called", 40)
	await _wait(60)


## This machine's own vow on him, broken.
func _breaks() -> void:
	_main.vow.take(VOW, _main._vow_world())
	_main.vow.broke()


## The tile outside his first door and one beside it, for the two of them.
func _by_the_door(f: BossFight) -> Array[Vector2i]:
	var first: Vector2i = Main.outside_door(f.room, f.data)
	var out: Array[Vector2i] = [first]
	for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1)] as Array[Vector2i]:
		if Movement.can_stand(f.data, Arena.spawn_feet(first + off)) and not f.room.walk.has_point(first + off):
			out.append(first + off)
	out.append(first)
	return out


func _until(yet: Callable) -> void:
	for i: int in 3000:
		if yet.call():
			return
		await physics_frame
	print("AGAIN %s: waited in vain" % _who)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String, after: int) -> void:
	await _wait(after)
	print("AGAIN %s %s: prompt %s, taken '%s', again '%s', money %d, called %s, notes %s" % [_who, what, _main.hud.prompt, _main.vow.taken, _main.vow.again,
		_main.player.inventory.count_of(ItemDB.MONEY), _main.boss_fight() != null and _main.boss_fight().called, _main.hud._note_texts])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_again_%s.png" % [_out, _who, what])
