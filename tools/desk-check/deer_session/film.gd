extends SceneTree
## Films the deer that cross the fields together (DeerHerd) in a session, on the host's screen and on a guest's at the same time. For list.txt, two lines that
## start together:
##   script|film.gd|--host=24661 --net-start=1 --class=paladin --test-altar-tier=1 --test-no-spawns --test-no-spread --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24661 --class=archer --bot=wait:99999
## The morning's note as each of them is told it, both by the herd, and the moment it takes fright at the guest.
## Pictures: OUT/<host | guest>_<n>_<told | graze | fright | run>.png.
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"
var _n: int = 0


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
	while _main.net.slots().size() < 2 or _main.folk == null or _main.visit == null:
		await physics_frame
	await _wait(120)
	if _who == "host":
		_main.world_progress().day = DeerHerd.FROM_DAY - 1
		_main.world_progress().revision += 1
		await _wait(12 * 60)  # to the guest that is a morning too: he has read of it before the one that is filmed
		_main.day_clock.set_ticks(DayClock.cycle() - 40)
		_main.net.host._phase_sent = -1
	while _main.sky_day() != DeerHerd.FROM_DAY:
		await physics_frame
	var said: Array[String] = []
	for i: int in 60 * 60:
		for t: String in _main.hud._note_texts:
			if not said.has(t):
				said.append(t)
				print("FILM %s hears at %d: %s" % [_who, _main.day_clock.ticks, t])
		if Array(_main.hud._note_texts).any(func(t: String) -> bool: return t.contains("사슴 떼")):
			break
		await physics_frame
	await _wait(20)
	await _shot("told")
	await _till(DeerHerd.ENTERS_BY / 2)
	if _who == "host":
		_place(130.0)
	await _till(DeerHerd.ENTERS_BY / 2 + 120)
	await _shot("graze")
	await _till(DeerHerd.ENTERS_BY / 2 + 180)
	if _who == "host":
		_place(50.0)
	await _till(DeerHerd.ENTERS_BY / 2 + 195)
	await _shot("fright")
	await _till(DeerHerd.ENTERS_BY / 2 + 230)
	await _shot("run")
	print("FILM %s done bad=%d" % [_who, _main.net.bad_messages])
	await _wait(300 if _who == "host" else 60)  # the guest has his last picture before the session ends
	quit()


## The guest `far` px from the middle of the herd on the altar's side, the host's player some way behind him.
func _place(far: float) -> void:
	var d: WorldData = _main.world.data
	var at: Vector2 = DeerHerd._midst(DeerHerd.members(_main.net.host.herd_on(Config.MAP_SURFACE))).pos
	var way: Vector2 = (d.altar_center_px() - at).normalized()
	for slot: int in _main.net.slots():
		var m: NetMember = _main.net.members[slot]
		for turn: int in 16:
			var spot: Vector2 = at + way.rotated(TAU * turn / 16.0) * (far if m != _main.net.local else far + 40.0)
			if Movement.can_stand(d, spot):
				m.player.teleport(spot)
				break


func _shot(what: String) -> void:
	_n += 1
	var herd: Creatures = _main.net.host.herd_on(Config.MAP_SURFACE) if _who == "host" else _main.net.client.combat.arena.herd
	var deer: Array = herd.list.filter(func(c: CreatureSim) -> bool: return c.kind == DeerHerd.KIND) \
		.map(func(c: CreatureSim) -> String: return "%s %s" % [Aim.feet_cell(c.pos), CreatureSim.STATE_NAMES[c.state]])
	print("FILM %s_%d_%s: tick=%d me=%s deer=%s notes=%s" % [_who, _n, what, _main.day_clock.ticks, Aim.feet_cell(_main.player.sim_position), deer, _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%d_%s.png" % [_out, _who, _n, what])


func _till(ticks: int) -> void:
	while _main.day_clock.ticks < ticks:
		await physics_frame


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
