extends "film.gd"
## --look=ma: five that go one way together, slantwise in the picture and straight across it. In each picture all of them should be drawn alike and look where they go;
## FILM says how each is drawn, and which way it went (degrees in the picture, 0 right, 90 down).
## OUT/<hounds | herd>_<down_right | right | up>_<a | b | c>.png
const WAYS: Dictionary[String, Vector2i] = {"down_right": Vector2i(1, 1), "right": Vector2i(1, 0), "up": Vector2i(0, -1)}


func _play() -> void:
	var p: Player = _main.player
	var a: Arena = _main.arena_here()
	var home: Vector2 = _open_ground(a)
	for name: String in WAYS:
		var way: Vector2 = Vector2(MapCam.now.key(WAYS[name])).normalized()
		p.teleport(home + way * 60.0)
		a.heretics.clear()
		await _wait(60)  # the camera is there
		for i: int in 5:
			a.spawn_heretic(home - way * (50.0 + 12.0 * (i % 3)) + way.orthogonal() * (i - 2) * 16.0, HereticSim.HOUND)
		await _film("hounds_" + name, func() -> Dictionary: return _shown().heretics)
		a.heretics.clear()
		p.teleport(home - way * 26.0)
		var ids: Array[int] = []
		for i: int in 5:
			ids.append(a.herd.spawn(&"deer", home + way * 8.0 * (i % 3) + way.orthogonal() * (i - 2) * 14.0).id)
		await _film("herd_" + name, func() -> Dictionary: return _shown().creatures)
		a.herd.list.clear()


## The middle of the most open ground out of the light.
func _open_ground(a: Arena) -> Vector2:
	var best: Vector2 = Arena.spawn_feet(FIELD)
	var most: int = -1
	for c: Vector2i in _tiles():
		var at: Vector2 = Arena.spawn_feet(c)
		if at.distance_to(a.safe.center) < a.safe.radius + 170.0:
			continue
		var free: int = 0
		for x: int in range(-112, 113, 16):
			for y: int in range(-112, 113, 16):
				free += int(Vector2(x, y).length() > 116.0 or Movement.can_stand(a.data, at + Vector2(x, y)))
		if free > most:
			most = free
			best = at
	print("FILM   on ", Aim.feet_cell(best), ", ", most, " of 225 places free")
	return best


func _tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(10, _main.world.data.size.y - 10, 2):
		for x: int in range(10, _main.world.data.size.x - 10, 2):
			out.append(Vector2i(x, y))
	return out


## Three pictures, 14 ticks apart.
func _film(what: String, bodies: Callable) -> void:
	await _wait(16)
	for part: String in ["a", "b", "c"]:
		var was: Dictionary[int, Vector2] = {}
		var now: Dictionary = bodies.call()
		for id: int in now:
			var body: Node2D = now[id]
			was[id] = body.position
		await _wait(14)
		await _shot(what + "_" + part)
		var said: PackedStringArray = []
		now = bodies.call()
		for id: int in was:
			if not now.has(id):
				continue
			var n: Node2D = now[id]
			var gone: Vector2 = n.position - was[id]
			var drawn: String = RigData.DIR_NAMES[(n as Heretic).facing] if n is Heretic else ["south", "east", "north"][(n as CreatureView).row]
			var rig: Node2D = (n as Heretic).rig if n is Heretic else (n as CreatureView).rig
			said.append("%s%s %d" % [drawn, " mirrored" if rig.scale.x < 0.0 else "", roundi(rad_to_deg(MapCam.now.in_picture(gone).angle())) if gone.length() > 1.0 else 999])
		print("FILM   ", ", ".join(said))
