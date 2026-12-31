extends SceneTree
## Films a vow in a session (docs/design/gear-late.md, "여럿이 하는 판"), on the host's screen and on a guest's at the same time: the leader is called back, the
## host has the vow of few wounds and the guest that of stepping aside, and each sees under the boss's bar how it stands while they fight: the guest slips past
## two blows, the host takes one; then a blow too many and the time that is over break them on the spot. The leader himself does nothing. For list.txt, two
## lines that start together:
##   script|film.gd|--host=24697 --net-start=1 --class=paladin --test-no-creatures --weather=clear --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24697 --class=archer --weather=clear --bot=wait:99999
## Pictures: OUT/<host | guest>_vow_<begun | counted | broken>.png
const Did := FightRecord.Did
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
	var f: BossFight = h.arenas[Config.MAP_DUNGEON].boss
	var both: Array[Player] = []
	for slot: int in _main.net.slots():
		both.append(_main.net.members[slot].player)
	f.frozen = true
	f.wake(both)
	f.hit(f.sim.hp, _main.player.get_instance_id())
	await _wait(NetProtocol.boss_death_ticks() + 60)
	f.call_back()
	_main.world_progress().set_paid(WorldProgress.BOSS_LEADER, WorldProgress.class_bits())  # a guest lets a vow go on a call he did not pay for
	await _wait(60)
	for slot: int in _main.net.slots():
		h.move_to_map(_main.net.members[slot], Config.MAP_DUNGEON)
	await _wait(120)
	_main.vow.take(&"few_wounds", _main._vow_world())
	await _wait(120)
	for i: int in both.size():
		both[i].teleport(f.sim.home + Vector2(24 * (2 * i - 1), 40))
	_main.camera.follow()
	var guest: Player = both.filter(func(p: Player) -> bool: return p != _main.player)[0]
	while not _main.vow.begun:
		await physics_frame
	await _shot("begun", 60)
	for i: int in 2:
		f.record.add(guest.get_instance_id(), Did.NEAR)
		await _wait(30)
	_main.player.take_hit(5)
	await _shot("counted", 90)
	f.record.ticks = Vow.number(&"stepped_aside", "ticks", guest.class_id()) - 60
	_main.player.vitals.invuln_ticks = 0
	_main.player.take_hit(5)
	await _shot("broken", 90)
	await _wait(240)


func _guest() -> void:
	while _main.current_map != Config.MAP_DUNGEON:
		await physics_frame
	await _wait(30)
	_main.vow.take(&"stepped_aside", _main._vow_world())
	while not _main.vow.begun:
		await physics_frame
	await _shot("begun", 50)
	while not _main.hud.vow_line.contains("2/"):
		await physics_frame
	await _shot("counted", 60)
	while not _main.vow.taken.is_empty():
		await physics_frame
	await _shot("broken", 30)
	await _wait(120)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String, after: int) -> void:
	await _wait(after)
	print("VOW %s %s: taken '%s', line '%s', notes %s" % [_who, what, _main.vow.taken, _main.hud.vow_line, _main.hud._note_texts])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_vow_%s.png" % [_out, _who, what])
