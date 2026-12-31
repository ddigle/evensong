extends SceneTree
## A guest's arrow goes with his mouse while the bow is drawn (DrawAim, NetProtocol.Op.AIM), on both screens; then with --test-draw=off, as it was. For
## list.txt, two lines that start together. The guest presses to his right and the mouse goes down round him, a quarter of a turn. Pictures,
## OUT/<host | client>_<held | off>_<press | half | leaves | flies>.png: the host too sees him turn; the arrow goes down on both. The lines "FILM ... aim" of the
## two say the same number (0 to the right, 64 down).
const STEPS: int = 6
const ROOM: Rect2i = Rect2i(-4, -4, 9, 12)
var _blind: bool = false
var _main: Main
var _who: String = "host"
var _kept: Dictionary[String, Image] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "client"
	while _main.net.slots().size() < 2 or _main.net.bots.bot == null:
		await physics_frame
	await _wait(120)
	var guest: Player = _main.player
	for slot: int in _main.net.slots():
		if _who == "host" and _main.net.members[slot] != _main.net.local:
			guest = _main.net.members[slot].player
	if _who == "host":
		guest.teleport(_meadow(guest.data))
		_main.player.teleport(guest.sim_position + Vector2(-28, 20))
	else:
		_main.net.bots.bot.parse("select:%d;aim:70,0;wait:99999" % (Config.START_WEAPON_SLOT + 1))
	await _wait(120)
	for word: String in ["held", "off"]:
		if _who == "client":
			guest.drawing.follow = DrawAim.WORDS[word]
			await _wait(30)  # the host waits for him
		await _one(word, guest)
		await _wait(150)
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [OS.get_environment("OUT"), name])
	print("FILM %s done" % _who)
	quit()


func _one(word: String, guest: Player) -> void:
	var a: Arena = _main.arena_here()
	var lands: int = Player.impact_tick_of(&"bow", RigData.Anim.BOW)
	if _who == "client":
		_main.net.bots.bot.parse("aim:70,0;use:2;wait:99999")
	for t: int in 300:
		if guest.action_anim == RigData.Anim.BOW:
			break
		await physics_frame
	await _shot(word + "_press")
	var half: bool = false
	var said: int = 0
	for t: int in 90:
		if not a.shots.is_empty() or guest.action_anim < 0:
			break
		if _who == "client" and guest.action_tick * STEPS / (lands - DrawAim.HELD_TICKS - 2) > said and said < STEPS:
			said += 1
			var to: Vector2 = Vector2.from_angle(PI / 2.0 * said / STEPS) * 70.0
			_main.net.bots.bot.parse("aim:%d,%d;wait:99999" % [roundi(to.x), roundi(to.y)])
		await physics_frame
		if not half and guest.action_tick >= lands / 2:
			half = true
			await _shot(word + "_half")
	await _shot(word + "_leaves")
	for t: int in 60:
		if not a.shots.is_empty():
			break
		await physics_frame
	if a.shots.is_empty():
		print("FILM %s %s: bad, no arrow" % [_who, word])
		return
	print("FILM %s %s: aim %d, he looks %d" % [_who, word, Combat.aim_code(a.shots[0].dir), guest.facing])
	await _wait(8)
	await _shot(word + "_flies")


## Open ground out of the light (swat_session/film.gd).
static func _meadow(d: WorldData) -> Vector2:
	var mid: Vector2i = Vector2i((d.altar_center_px() / Config.TILE).floor())
	for ring: int in range(18, 48):
		for x: int in range(-ring, ring + 1):
			for y: int in [-ring, ring] as Array[int]:
				if _open(d, Rect2i(mid + Vector2i(x, y) + ROOM.position, ROOM.size)):
					return Arena.spawn_feet(mid + Vector2i(x, y))
	return Arena.spawn_feet(mid)


static func _open(d: WorldData, r: Rect2i) -> bool:
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			if not d.in_bounds(Vector2i(x, y)) or not Movement.can_stand(d, Arena.spawn_feet(Vector2i(x, y))):
				return false
	return true


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	print("FILM %s %s" % [_who, what])
	if not _blind:
		await RenderingServer.frame_post_draw
		_kept["%s_%s" % [_who, what]] = root.get_texture().get_image()
