extends SceneTree
## Films ground taken back round a broken shrine (Reclaimed) in a session, on the host's screen and on a guest's at the same time. For list.txt, two lines that
## start together:
##   script|film.gd|--host=24661 --net-start=1 --class=paladin --test-no-spawns --test-no-creatures --test-no-spread --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24661 --class=archer --bot=wait:99999
## The host cleanses the ground as the guest stands by it: both see the row and the word. The next dawn both are told where something came up, each from where
## he stands. Pictures: OUT/<host | guest>_<n>_<what>.png.
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"
var _n: int = 0
var _at: Vector2i = Vector2i.ZERO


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
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(120)
	var d: WorldData = _main.world.data
	var home: Vector2 = _main.player.sim_position
	if _who == "host":
		_clock(3 * 60 * 60)
		_at = d.footprints(WorldData.PLACEABLE_ASH_SHRINE)[0].position
		_put(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, _at, WorldData.PLACEABLE_ASH_SHRINE_BROKEN))
		_place(Villagers.feet(_at + Vector2i(0, 1)), Villagers.feet(_at + Vector2i(2, 1)))
	while d.footprints(WorldData.PLACEABLE_ASH_SHRINE_BROKEN).is_empty():
		await physics_frame
	_at = d.footprints(WorldData.PLACEABLE_ASH_SHRINE_BROKEN)[0].position
	await _wait(150)
	await _shot("all_there")
	if _who == "host":
		await _wait(60)
		for e: EditLog.WorldEdit in Purify.edits_for(d, Reclaimed.round_of(_at).filter(func(c: Vector2i) -> bool: return Purify.is_corrupted(d, c))):
			_put(e)
	while Reclaimed.ash_left(d, _at) > 0:
		await physics_frame
	await _wait(60)
	await _shot("taken_back")
	if _who == "host":
		await _wait(60)
		_place(home, home + Vector2(32, 0))
		_clock(DayClock.cycle() - 60)
	for i: int in 3600:
		if Array(_main.hud._note_texts).any(func(t: String) -> bool: return t.begins_with("되찾은 터에")):  # the morning's words come one by one
			break
		await physics_frame
	await _wait(20)
	await _shot("told")
	print("FILM %s done bad=%d" % [_who, _main.net.bad_messages])
	await _wait(120)
	quit()


func _put(e: EditLog.WorldEdit) -> void:
	_main.net.host.apply_world_edit(e, Config.MAP_SURFACE)


## The clock at `ticks` on the host, and the guest told of it.
func _clock(ticks: int) -> void:
	_main.day_clock.set_ticks(ticks)
	_main.net.host._phase_sent = -1


func _place(hosts: Vector2, guests: Vector2) -> void:
	for slot: int in _main.net.slots():
		var m: NetMember = _main.net.members[slot]
		m.player.teleport(hosts if m == _main.net.local else guests)


func _shot(what: String) -> void:
	_n += 1
	var d: WorldData = _main.world.data
	print("FILM %s_%d_%s: day=%d me=%s shrine=%s left=%d lying=%s row=%s|%s notes=%s" % [_who, _n, what, _main.world_progress().day if _main.world_progress() != null else -1,
		Aim.feet_cell(_main.player.sim_position), _at, Reclaimed.ash_left(d, _at), Reclaimed.lying(d, _at), _main.hud.next_step, _main.hud.next_hint, _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%d_%s.png" % [_out, _who, _n, what])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
