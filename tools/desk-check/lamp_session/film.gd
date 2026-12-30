extends SceneTree
## Films the evening the village's lamps are lit by hand (LampEvening) in a session, on the host's screen and on a guest's at the same time. For list.txt, two
## lines that start together:
##   script|film.gd|--host=24658 --net-start=1 --class=paladin --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24658 --class=archer --weather=clear --bot=wait:99999
## Both stand by the same two lamps; the host lights the first, the guest the second, each by F; then both press at the third in one moment; the host's player
## lights the rest, and the last is the guest's.
## Pictures: OUT/<host | guest>_<what>_<ticks since it burns here>.png, written at the end.
const AT: PackedInt32Array = [2, 12, 30]
const FAR: float = 1.4 * Config.TILE
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"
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
	if _who == "host":
		_main.raise_village(true)
		await _wait(30)
		_main.world_progress().day = LampEvening.next(_main.world.data.world_seed)
		_main.world_progress().revision += 1
		_main.day_clock.set_ticks(LampEvening.FROM - 60)
		_main.net.host._phase_sent = -1
	while lamps.waiting.is_empty():
		await physics_frame
	await _wait(60)
	await _keep("begins")
	var line: Array[int] = _by_way(lamps)
	print("FILM %s: %d lamps are out, in the order %s" % [_who, lamps.total, line])
	await _turn(line[0], "host")
	await _turn(line[1], "guest")
	await _turn(line[2], "both")
	for i: int in line.slice(3, -1):
		await _turn(i, "host", false)
	await _turn(line[-1], "guest")
	await _wait(60)
	await _keep("all")
	print("FILM %s done lit=%d/%d marked=%s notes=%s bad=%d" % [_who, lamps.lit(), lamps.total, _main.world_progress().marked(WorldProgress.MARK_LAMPS), _main.hud._note_texts,
		_main.net.bad_messages])
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	await _wait(60)
	quit()


## The lamps in the order one walks them from the altar: the same on both machines.
func _by_way(lamps: LampEvening) -> Array[int]:
	var line: Array[int] = []
	var left: Array[int] = lamps.waiting.duplicate()
	var at: Vector2 = _main.world.data.altar_center_px()
	while not left.is_empty():
		left.sort_custom(func(a: int, b: int) -> bool: return lamps.posts[a].foot.distance_to(at) < lamps.posts[b].foot.distance_to(at))
		at = lamps.posts[left[0]].foot
		line.append(left.pop_front())
	return line


## Lamp `i`, lit by `who`; `shown`: filmed as it comes to burn here.
func _turn(i: int, who: String, shown: bool = true) -> void:
	var lamps: LampEvening = _main.lamp_evening
	if _who == "host":
		_place(lamps.posts[i].foot)
	await _wait(60 if shown else 25)
	if shown:
		await _keep("%d_before" % i)
	if who in [_who, "both"]:
		_face(lamps.posts[i].foot)
		print("FILM %s: F by lamp %d: %s" % [_who, i, _main.prompt_for(_main.player)])
		_main.pick_up()
	for n: int in 200:
		if not lamps.waiting.has(i):
			break
		await physics_frame
	print("FILM %s: lamp %d by %s: burns=%s lit=%d/%d notes=%s" % [_who, i, who, not lamps.waiting.has(i), lamps.lit(), lamps.total, _main.hud._note_texts])
	if not shown:
		return
	var age: int = 0
	for at: int in AT:
		while age < at:
			await physics_frame
			age += 1
		await _keep("%d_%02d" % [i, at])


## The two of them by the lamp whose foot is at `foot`, wherever there is room.
func _place(foot: Vector2) -> void:
	var spots: Array[Vector2] = []
	for n: int in 16:
		var at: Vector2 = foot + Vector2.from_angle(PI / 2.0 + ceili(n / 2.0) * (TAU / 16.0) * (1.0 if n % 2 == 0 else -1.0)) * FAR
		if Movement.can_stand(_main.world.data, at) and spots.all(func(o: Vector2) -> bool: return o.distance_to(at) > Config.TILE):
			spots.append(at)
	var slots: Array = _main.net.slots()
	for n: int in mini(slots.size(), spots.size()):
		var m: NetMember = _main.net.members[slots[n]]
		m.player.teleport(spots[n])


func _face(foot: Vector2) -> void:
	_main.player.aim_sector = posmod(roundi((foot - _main.player.sim_position).angle() / (TAU / 8.0)), 8)


func _keep(what: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	_kept["%s_%s" % [_who, what]] = root.get_texture().get_image()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
