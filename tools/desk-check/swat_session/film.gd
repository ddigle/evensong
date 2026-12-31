extends SceneTree
## A guest's sword knocks a crossbow's bolt out of the air (Swat), on both screens, and then the host's own does. For list.txt, two lines that start together.
## Pictures, OUT/<host | client>_<guest | own>_<ticks since it was struck there>.png: a small spark where the sword met it, and the arrow, turning over, falls and
## lies on the ground; nobody is hurt. `_missing`: nothing was struck.
const FAR: float = 110.0
## Ticks after the bolt is seen that the swing is pressed (tests/test_net_swat.gd: the middle of those in time, some sooner for the way between).
const PRESS: int = 12
const AGES: PackedInt32Array = [2, 6, 12, 20, 32]
const ROOM: Rect2i = Rect2i(-4, -4, 12, 9)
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
	_who = "host" if _main.net.is_host() else "client"
	while _main.net.slots().size() < 2 or _main.net.bots.bot == null:
		await physics_frame
	await _wait(120)
	var him: Player = null
	for slot: int in _main.net.slots():
		if _main.net.members[slot] != _main.net.local:
			him = _main.net.members[slot].player
	var guest: Player = him if _who == "host" else _main.player
	var host: Player = _main.player if _who == "host" else him
	if _who == "host":
		guest.teleport(_meadow(guest.data))
		host.teleport(guest.sim_position + Vector2(-20, 36))
	_main.net.bots.bot.parse("select:%d;wait:99999" % (Config.START_WEAPON_SLOT + 1))
	await _wait(90)
	for row: Array in [["guest", guest], ["own", host]]:
		var name: String = row[0]
		var who: Player = row[1]
		await _bolt_at(name, who)
	print("FILM %s done" % _who)
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	await _wait(60)
	quit()


## A crossbow lets one go at `who`, who strikes it.
func _bolt_at(name: String, who: Player) -> void:
	var a: Arena = _main.arena_here()
	var before: int = _struck()
	var h: HereticSim = null
	if _who == "host":
		h = a.spawn_heretic(who.sim_position + Vector2(FAR, 0), HereticSim.CROSSBOW)
		h.stun_ticks = 900
		await _wait(60)
		a._shoot_bolt(h, Vector2.LEFT)
	for i: int in 300:
		if not _main.arena_here().bolts.is_empty():
			break
		await physics_frame
	await _wait(PRESS)
	if who == _main.player:
		_main.net.bots.bot.parse("aim:40,-14;use:2;aim:off;wait:99999")
	for i: int in 90:
		if _struck() > before:
			break
		await physics_frame
	await _shots(name if _struck() > before else name + "_missing")
	print("FILM %s: %s has %d hp" % [_who, name, who.vitals.hp])
	if h != null:
		a.heretics.erase(h)
	await _wait(150)


## How many this machine showed.
func _struck() -> int:
	return Feel._live.played.get(&"swat", 0)


## Open ground out of the light (third/film.gd).
static func _meadow(d: WorldData) -> Vector2:
	var mid: Vector2i = Vector2i((d.altar_center_px() / Config.TILE).floor())
	for ring: int in range(18, 48):
		for x: int in range(-ring, ring + 1):
			for y: int in [-ring, ring] as Array[int]:
				var c: Vector2i = mid + Vector2i(x, y)
				if _open(d, Rect2i(c + ROOM.position, ROOM.size)):
					return Arena.spawn_feet(c)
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


func _shots(what: String) -> void:
	var from: int = Engine.get_physics_frames()
	print("FILM %s %s" % [_who, what])
	for age: int in AGES:
		while Engine.get_physics_frames() < from + age:
			await physics_frame
		if not _blind:
			await RenderingServer.frame_post_draw
			_kept["%s_%s_%02d" % [_who, what, age]] = root.get_texture().get_image()
