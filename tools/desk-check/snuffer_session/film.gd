extends SceneTree
## Films who puts out the lamps of the pilgrims' road (Snuffer) in a session, on the host's screen and on a guest's at the same time (list.txt: two lines that
## start together): what is said by the second way down on a day with heretics below (MixedDay), then his ring by the first lamp, the lamp dark, the first lamp lit again while he stands by the second (he turns, a "!" over him), the fight, and
## that he walks back to the one lit again once both are gone. Pictures: OUT/<host | guest>_<n>_<what>.png, written at the end; the words say what each machine has of him.
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"
var _n: int = 0
var _kept: Dictionary[String, Image] = {}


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
	physics_frame.connect(_alone)
	while _main.net.slots().size() < 2 or _main.arena_here() == null:
		await physics_frame
	await _wait(120)
	var d: WorldData = _main.world.data
	var mixed: int = 1
	while MixedDay.kind_on(d.world_seed, mixed) == &"":
		mixed += 1
	if _who == "host":
		_day(mixed, Config.DAY_TICKS / 2)
		_place(DungeonGen.arrival_below(SurfaceGen.entrance2_rect(d)), 2.0)
	await _till(func() -> bool: return _main.sky_day() == mixed)
	await _wait(60)
	await _keep("mixed")
	await _wait(120 if _who == "host" else 0)  # till the guest has his picture too
	if _who == "host":
		for i: int in 6:
			var left: Array[PilgrimRoad.Post] = PilgrimRoad.wanted(PilgrimRoad.posts(d))
			if not left.is_empty():
				_lamp(PilgrimRoad.spot(d, left[0]), WorldData.PLACEABLE_LANTERN)
		_day(PilgrimRoad.FIRST_DAY + Snuffer.AFTER_DAYS, Config.DAY_TICKS + Snuffer.COMES_AFTER_TICKS)
		await _wait(30)
		_snuffer().start_for_test(_main.arena_here())
		if _snuffer().him == null:
			print("FILM host: nobody set out")
			quit(1)
			return
		_place(Arena.spawn_feet(_snuffer().lamps[0]), 4.0)
	await _till(func() -> bool: return _snuffer() != null and _snuffer().stood > Snuffer.STANDS_TICKS / 2)
	await _keep("ring")
	var first: Vector2i = Vector2i(-1, -1)
	await _till(func() -> bool: return not _dark().is_empty())
	first = _dark()[0]
	await _wait(30)
	await _keep("dark")
	await _till(func() -> bool: return _snuffer().stood > 120)
	if _who == "host":
		_place(Arena.spawn_feet(first), 1.5)
		await _wait(20)
		_lamp(first, WorldData.PLACEABLE_LANTERN)
	await _till(func() -> bool: return _dark().is_empty())
	await _wait(30)
	await _keep("turns")
	await _wait(120)
	await _keep("comes")
	if _who == "host":
		_place(d.altar_center_px(), 2.0)
	await _till(func() -> bool: return _snuffer().stood > 60)
	if _who == "host":
		_place(_snuffer().him.pos, 4.0)
	await _wait(60)
	await _keep("goes_on")
	print("FILM %s done bad=%d ticks=%d" % [_who, _main.net.bad_messages, Engine.get_physics_frames()])
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	await _wait(120 if _who == "host" else 30)
	quit()


## Nobody else comes up (--test-no-spawns would hold him too).
func _alone() -> void:
	if _who == "host" and _main.arena_here() != null:
		_main.arena_here().spawn_timer = 0


func _day(day: int, ticks: int) -> void:
	var p: WorldProgress = _main.world_progress()
	p.day = day
	p.revision += 1
	_main.day_clock.set_ticks(ticks)
	_main.net.host._phase_sent = -1


func _snuffer() -> Snuffer:
	var a: Arena = _main.arena_here()
	return a.snuffer if a != null else null


## The lamps of the road that are out, as this machine has them.
func _dark() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p: PilgrimRoad.Post in PilgrimRoad.posts(_main.world.data):
		if p.out.x >= 0:
			out.append(p.out)
	return out


func _lamp(c: Vector2i, what: int) -> void:
	_main.net.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, what), Config.MAP_SURFACE, true)


## The two of them some `tiles` from `at`, wherever there is room.
func _place(at: Vector2, tiles: float) -> void:
	var spots: Array[Vector2] = []
	for n: int in 16:
		var spot: Vector2 = at + Vector2.from_angle(PI / 2.0 + ceili(n / 2.0) * (TAU / 16.0) * (1.0 if n % 2 == 0 else -1.0)) * tiles * Config.TILE
		if Movement.can_stand(_main.world.data, spot) and spots.all(func(o: Vector2) -> bool: return o.distance_to(spot) > 1.2 * Config.TILE):
			spots.append(spot)
	var slots: Array = _main.net.slots()
	for n: int in mini(slots.size(), spots.size()):
		var m: NetMember = _main.net.members[slots[n]]
		m.player.teleport(spots[n])


func _keep(what: String) -> void:
	_n += 1
	var said: Array = []
	for h: HereticSim in _main.arena_here().heretics:
		if h.elite and h.alive():
			said.append("%s at %s state=%d mark=%s prayer=%d" % [h.kind, Aim.feet_cell(h.pos), h.state, h.startled > 0 or h.taunted(), h.prayer])
	print("FILM %s_%d_%s: day=%d ring=%.1f dark=%s notes=%s | %s" % [_who, _n, what, _main.sky_day(), _snuffer().ring_px() if _snuffer() != null else -1.0, _dark(),
		_main.hud._note_texts, "; ".join(said)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	_kept["%s_%d_%s" % [_who, _n, what]] = root.get_texture().get_image()


func _till(done: Callable) -> void:
	while not done.call():
		await physics_frame


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
