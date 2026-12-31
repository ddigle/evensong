extends SceneTree
## ● R124: a session seen with its ground turned. The host alone asked for it (--look=ma); the guest hears of it with the world. For list.txt, two lines that start
## together. The guest (an archer) shoots at the head of a foe to the right of him in the picture, then of one straight up from him: on the open field, then in the
## dungeon, which he comes to after the host, and up on the field again; then the host's game ends and he plays on alone, seen as before, and shoots once more.
## Pictures: OUT/<host | guest>_<field | below | back | alone>_<right | up>_<flies | hit>.png. On both screens the arrow goes through the figure it was aimed at.
## The lines "FILM ... hit" say it too, and which way of the map the picture's right and up are ("bad" where not all is so).
const FIELD: Vector2i = Vector2i(60, 76)
const WAYS: Dictionary[String, Vector2] = {"right": Vector2(80, 0), "up": Vector2(0, -80)}
const HEAD: float = 20.0
var _blind: bool = false
var _main: Main
var _who: String = "host"
var _guest: Player


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "guest"
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(150)
	_guest = _main.player
	for slot: int in _main.net.slots():
		if _who == "host" and _main.net.members[slot] != _main.net.local:
			_guest = _main.net.members[slot].player
	if _who == "host":
		_arm()
		_stand(Arena.spawn_feet(FIELD))
	await _wait(120)
	await _both("field")
	await _go_to(Config.MAP_DUNGEON)
	if _who == "host":
		_stand(_room(_guest.data))
	await _wait(150)
	await _both("below")
	await _go_to(Config.MAP_SURFACE)
	if _who == "host":
		_stand(Arena.spawn_feet(FIELD))
	await _wait(150)
	await _both("back")
	if _who == "guest":
		while _main._in_session():
			await physics_frame
		await _wait(120)
		await _both("alone")
	print("FILM %s done bad_messages=%d" % [_who, _main.net.bad_messages])
	quit()


## Both to `map`, the host first.
func _go_to(map: int) -> void:
	if _who == "host":
		_main.net.host.move_to_map(_main.net.local, map)
		await _wait(120)
		for slot: int in _main.net.slots():
			if _main.net.members[slot] != _main.net.local:
				_main.net.host.move_to_map(_main.net.members[slot], map)
	while _main.current_map != map or _guest.data.map_id != map:
		await physics_frame
	await _wait(60)


## The host: a bow for the guest.
func _arm() -> void:
	for slot: int in _main.net.slots():
		var m: NetMember = _main.net.members[slot]
		if m.player == _guest:
			m.player.inventory.slots[0] = ItemStack.new(&"bow", 1, ItemDB.Grade.NONE)
			m.player.inventory.select(0)
			m.inventory_dirty = true


func _stand(at: Vector2) -> void:
	_guest.teleport(at)
	_main.player.teleport(at + MapCam.now.on_map(Vector2(-26, 22)))


func _both(where: String) -> void:
	for way: String in WAYS:
		await _one(where, way)


func _one(where: String, way: String) -> void:
	var a: Arena = _main.arena_here()
	var from: Vector2 = _guest.sim_position
	if _who == "host" or not _main._in_session():
		a.heretics.clear()
		var h: HereticSim = a.spawn_heretic((from + MapCam.now.on_map(WAYS[way])).round())
		h.stun_ticks = 600  # he stands where he is
	for t: int in 240:
		if a.heretics.size() == 1 and a.heretics[0].pos.distance_to(from + MapCam.now.on_map(WAYS[way])) < 40.0:
			break
		await physics_frame
	if a.heretics.is_empty():
		print("FILM %s %s %s: bad, no foe" % [_who, where, way])
		return
	var foe: HereticSim = a.heretics[0]
	var hp: int = foe.hp
	if _who == "guest":
		_guest.test_aim = foe.pos + Combat.lifted(HEAD) - _guest.sim_position
		Input.action_press(&"use_item")
		await _wait(3)
		Input.action_release(&"use_item")
	for t: int in 120:
		if not a.shots.is_empty():
			break
		await physics_frame
	await _wait(5)
	await _shot("%s_%s_flies" % [where, way])
	for t: int in 60:
		if foe.hp < hp:
			break
		await physics_frame
	await _shot("%s_%s_hit" % [where, way])
	var right: Vector2 = MapCam.now.on_map(Vector2.RIGHT)
	var up: Vector2 = Combat.lifted(1.0)
	var well: bool = foe.hp < hp and MapCam.now == MapCam.MA and up.is_equal_approx(MapCam.now.on_map(Vector2.UP))
	print("FILM %s %s %s: hit=%s right=%.2f,%.2f up=%.2f,%.2f%s" % [_who, where, way, foe.hp < hp, right.x, right.y, up.x, up.y, "" if well else " bad"])
	_guest.test_aim = null
	await _wait(100)


## Open floor of the dungeon, the nearest to where one comes in.
func _room(d: WorldData) -> Vector2:
	var from: Vector2i = Aim.feet_cell(_guest.sim_position)
	for ring: int in 40:
		for x: int in range(-ring, ring + 1):
			for y: int in range(-ring, ring + 1):
				var c: Vector2i = from + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == ring and _open(d, Rect2i(c - Vector2i(5, 5), Vector2i(10, 8))):
					return Arena.spawn_feet(c)
	print("FILM %s: bad, no room" % _who)
	return _guest.sim_position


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
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _who, what])
