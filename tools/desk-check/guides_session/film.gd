extends SceneTree
## Films what the village's beasts do for one player in a session, on the host's screen and on a guest's at the same time. For list.txt, two lines that start
## together:
##   script|film.gd|--host=24660 --net-start=1 --class=paladin --map=new --seed=8 --test-altar-tier=2 --test-collection=3 --test-no-spawns --test-no-creatures --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24660 --class=archer
## In the morning both stand by the hare that lives in the host's village (LostHare), then the guest strokes the lamp fox and walks after it to the light's edge
## (FoxWay): on the host's screen it stays where it was, and the guest walks alone. (The guest has no bot: he is walked by the keys.)
## Pictures: OUT/<host | guest>_<hare | stroked | walks | looks>.png, each at the same tick of the day on both.
const NEAR_PX: float = 26.0
const KEYS: Dictionary[StringName, Vector2] = {&"move_left": Vector2.LEFT, &"move_right": Vector2.RIGHT, &"move_up": Vector2.UP, &"move_down": Vector2.DOWN}
## The ticks of the day: the clock is set to the first; the rest are the pictures'.
const FROM: int = 300
const HARE: int = FROM + 240
const FOX: int = HARE + 60
const STROKED: int = FOX + 220
const WALKS: int = STROKED + 100
const LOOKS: int = STROKED + 700
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"
var _fox: VillageBeasts.Beast
var _trail: PackedVector2Array = []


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
		LostHare.settle(_main.world_progress())
		_main.day_clock.set_ticks(FROM)
		_main.net.host._phase_sent = -1
		_place(Villagers.feet(LostHare.den(_main.world.data) + Vector2i(0, 2)))
	while _main.day_clock.ticks > HARE or not LostHare.lives(_main.world_progress()):
		await physics_frame
	await _till(HARE)
	await _shot("hare")
	for b: VillageBeasts.Beast in _main.beasts.beasts:
		_fox = b if b.kind == &"lamp_fox" else _fox
	if _fox == null:
		print("FILM %s: no fox" % _who)
		quit()
		return
	await _till(FOX)
	while _fox.sim.walking or _fox.shown < 1.0:
		await physics_frame
	if _who == "host":
		_place(_fox.sim.pos + _beside() * 16.0)
	else:
		await _wait(60)
		_main.player.aim_sector = Aim.sector(_fox.sim.pos - _main.player.sim_position)
		await _wait(5)
		print("FILM guest: F: %s %s" % [_main.prompt_for(_main.player), _main.pick_up()])
	await _till(STROKED)
	await _shot("stroked")
	await _till(WALKS)
	await _shot("walks")
	await _till(LOOKS)
	await _shot("looks")
	_press(Vector2.ZERO)
	print("FILM %s done bad=%d" % [_who, _main.net.bad_messages])
	await _wait(60)
	quit()


## A side of the fox there is room on.
func _beside() -> Vector2:
	for i: int in 4:
		var to: Vector2 = Vector2.from_angle(PI / 2.0 + i * PI / 2.0)
		if VillageBeasts.is_way(_main.world.data, _fox.sim.pos, _fox.sim.pos + to * 20.0):
			return to
	return Vector2.DOWN


## The guest at `feet`, the host's player two tiles beside him.
func _place(feet: Vector2) -> void:
	for slot: int in _main.net.slots():
		var m: NetMember = _main.net.members[slot]
		m.player.teleport(feet if m != _main.net.local else feet + Vector2(2.0 * Config.TILE, 0.0))


## Till tick `ticks` of the day; the guest goes after his fox meanwhile, once it leads.
func _till(ticks: int) -> void:
	while _main.day_clock.ticks < ticks:
		if _who == "guest" and _fox != null and _fox.goal != null:
			_after()
		else:
			_press(Vector2.ZERO)
		await physics_frame


func _after() -> void:
	var me: Vector2 = _main.player.sim_position
	if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(_fox.sim.pos) > 6.0:
		_trail.append(_fox.sim.pos)
	while _trail.size() > 1 and me.distance_to(_trail[0]) < 5.0:
		_trail.remove_at(0)
	_press(_trail[0] - me if me.distance_to(_fox.sim.pos) > NEAR_PX else Vector2.ZERO)


func _press(way: Vector2) -> void:
	for k: StringName in KEYS:
		if way.dot(KEYS[k]) > 2.0:  # px off: else he hangs on a corner
			Input.action_press(k)
		else:
			Input.action_release(k)


func _shot(what: String) -> void:
	print("FILM %s_%s: tick=%d hare=%s | fox=%s goal=%s | me=%s | notes=%s" % [_who, what, _main.day_clock.ticks,
		Aim.feet_cell(_main.hare._at) if _main.hare.me != null else "none", Aim.feet_cell(_fox.sim.pos) if _fox != null else "-",
		(_fox.goal.look / Config.TILE).floor() if _fox != null and _fox.goal != null else "none", Aim.feet_cell(_main.player.sim_position), _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _who, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
