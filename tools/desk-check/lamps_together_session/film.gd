extends SceneTree
## Films the villagers going out to the lamps (LampHelp) in a session, on the host's screen and on a guest's at the same time. For old.txt, two lines that
## start together (new.txt: the same in the river village, --map=new --seed=8):
##   script|film.gd|--host=24663 --net-start=1 --class=paladin --village=oak --seed=5 --test-altar-tier=2 --test-no-spawns --test-no-creatures --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24663 --class=archer --bot=wait:99999
## The evening after which they will: the host's player lights them all. By day before the next one: what the first villager he meets says to each. That evening:
## both by the altar as they are on their way, then both by one's lamp before and as it burns, and the ways as each machine has them (words: they must be equal).
## Pictures: OUT/<host | guest>_<n>_<what>.png, written at the end.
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
	while _main.net.slots().size() < 2 or _main.folk == null or _main.visit == null:
		await physics_frame
	await _wait(120)
	var lamps: LampEvening = _main.lamp_evening
	var world_seed: int = _main.world.data.world_seed
	var first: int = _dry(world_seed, LampEvening.FROM_DAY)
	var second: int = _dry(world_seed, first + 1)
	if _who == "host":
		_main.raise_village(true)
		await _wait(30)
		_main.world_progress().tales[LampHelp.KEY] = LampHelp.AFTER - 1
		_day(first, LampEvening.FROM - 60)
	while lamps.waiting.is_empty():
		await physics_frame
	print("FILM %s: day %d, villagers out: %d" % [_who, _main.sky_day(), lamps.errands.size()])
	await _wait(60)
	if _who == "host":
		for i: int in lamps.waiting.duplicate() as Array[int]:
			lamps.light(i)
			await _wait(8)
	while not lamps.waiting.is_empty():
		await physics_frame
	await _wait(90)
	await _keep("last_alone")

	if _who == "host":
		_day(second, LampEvening.FROM - 20 * 60)
	while _main.sky_day() != second:
		await physics_frame
	await _wait(8 * 60)
	_main.put_test_hello(&"miller")
	await _wait(80)
	await _keep("promise")
	if _who == "host":
		_place(_main.world.data.altar_center_px() + Vector2(0.0, 3.5 * Config.TILE))
	while lamps.errands.is_empty():
		await physics_frame
	print("FILM %s ways: %s" % [_who, ", ".join(lamps.errands.map(func(e: LampHelp.Errand) -> String: return "%s:%d@%d-%d" % [e.id, e.lamp, e.at, e.until]))])
	await _till(LampEvening.FROM + 5 * 60)
	await _keep("on_their_way")
	var last: LampHelp.Errand = lamps.errands[-1]
	if _who == "host":
		_place(lamps.posts[last.lamp].foot)
	await _till(last.at - 30)
	await _keep("there")
	await _till(last.at + 40)
	await _keep("burns")
	await _till(last.until + 60)
	await _keep("goes_on")
	print("FILM %s done lit=%d/%d by=%s bad=%d" % [_who, lamps.lit(), lamps.total, lamps.by, _main.net.bad_messages])
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	await _wait(120 if _who == "host" else 30)
	quit()


func _day(day: int, ticks: int) -> void:
	var p: WorldProgress = _main.world_progress()
	p.day = day
	p.marks = 0
	p.revision += 1
	_main.day_clock.set_ticks(ticks)
	_main.net.host._phase_sent = -1


static func _dry(world_seed: int, from: int) -> int:
	var day: int = LampEvening.next(world_seed, from)
	while not Weather.rains(world_seed, day).is_empty() or Feast.on(world_seed, day):
		day = LampEvening.next(world_seed, day + 1)
	return day


## The two of them some three tiles from `at`, wherever there is room.
func _place(at: Vector2) -> void:
	var spots: Array[Vector2] = []
	for n: int in 16:
		var spot: Vector2 = at + Vector2.from_angle(PI / 2.0 + ceili(n / 2.0) * (TAU / 16.0) * (1.0 if n % 2 == 0 else -1.0)) * 3.0 * Config.TILE
		if Movement.can_stand(_main.world.data, spot) and spots.all(func(o: Vector2) -> bool: return o.distance_to(spot) > 1.5 * Config.TILE):
			spots.append(spot)
	var slots: Array = _main.net.slots()
	for n: int in mini(slots.size(), spots.size()):
		var m: NetMember = _main.net.members[slots[n]]
		m.player.teleport(spots[n])


func _keep(what: String) -> void:
	_n += 1
	var at: Array = _main.folk.views.map(func(v: VillagerView) -> String: return "%s%s%s" % [v.id, Aim.feet_cell(v.position), " \"%s\"" % " ".join(v.bubble.lines) if v.bubble.talking() else ""])
	print("FILM %s_%d_%s: tick=%d day=%d lit=%d/%d by=%s notes=%s | %s" % [_who, _n, what, _main.day_clock.ticks - LampEvening.FROM, _main.sky_day(), _main.lamp_evening.lit(),
		_main.lamp_evening.total, _main.lamp_evening.by, _main.hud._note_texts, " ".join(at)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	_kept["%s_%d_%s" % [_who, _n, what]] = root.get_texture().get_image()


func _till(ticks: int) -> void:
	while _main.day_clock.ticks < ticks:
		await physics_frame


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
