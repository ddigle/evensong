extends SceneTree
## Films the night many stars fall (StarShower) in a session, on the host's screen and on a guest's at the same time. For list.txt, two lines that start together:
##   script|film.gd|--host=24659 --net-start=1 --class=paladin --test-altar-tier=1 --test-no-spawns --test-no-creatures --test-no-spread --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24659 --class=archer --bot=wait:99999
## Both stand by where the first comes down and see it fall and land; as all are down the guest takes it, and both are told how many are left; then they stand by
## the second.
## Pictures: OUT/<host | guest>_<n>_<what>.png.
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
	var d: WorldData = _main.world.data
	var night: int = StarShower.night_of(d.world_seed)
	if _who == "host":
		_main.raise_village(true)
		await _wait(30)
		_main.world_progress().day = night
		_main.world_progress().revision += 1
		_at(StarShower.tick_of(0) - FallingStar.FALL_TICKS - 90)
	while _main.sky_day() != night or _main.shower.stars.is_empty() or _main.shower.stars[0].at.x < 0:
		await physics_frame
	var stars: Array[FallingStar] = _main.shower.stars
	print("FILM %s: day=%d they fall at %s" % [_who, night, stars.map(func(s: FallingStar) -> Vector2i: return s.at)])
	if _who == "host":
		_place(stars[0].at)
	await _till(stars[0].tick - 60)
	await _shot("falls")
	await _till(stars[0].tick + 10)
	await _shot("lands")
	await _till(stars[4].tick + 90)
	await _shot("all_down")
	if _who == "guest":
		_main.player.aim_sector = Aim.Sector.NORTH
		print("FILM guest: F: %s %s" % [_main.prompt_for(_main.player), _main.pick_up()])
	await _wait(40)
	await _shot("one_taken")
	if _who == "host":
		_place(stars[1].at)
	await _wait(90)
	await _shot("second")
	print("FILM %s done bad=%d collection=%s" % [_who, _main.net.bad_messages, _main.world_collection().has(&"star_found")])
	await _wait(60)
	quit()


## The clock at `ticks` on the host, and the guest told of it.
func _at(ticks: int) -> void:
	_main.day_clock.set_ticks(ticks)
	_main.net.host._phase_sent = -1


## The guest below tile `c`, the host's player two tiles further off.
func _place(c: Vector2i) -> void:
	for slot: int in _main.net.slots():
		var m: NetMember = _main.net.members[slot]
		m.player.teleport(Villagers.feet(c + (Vector2i(0, 1) if m != _main.net.local else Vector2i(2, 1))))


func _shot(what: String) -> void:
	_n += 1
	print("FILM %s_%d_%s: tick=%d me=%s left=%s notes=%s" % [_who, _n, what, _main.day_clock.ticks, Aim.feet_cell(_main.player.sim_position),
		_main.shower.left(_main.world.data, _main.day_clock.ticks), _main.hud._note_texts])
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
