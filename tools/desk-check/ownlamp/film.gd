extends SceneTree
## The light a player carries in the wide dungeons (DeepLamps.own, View3D.bears): alone with four heretics about him, and nine players together, at the way in,
## on the darkest floor near it and under a lamp. For list.txt:
##   script|film.gd|--map=new --class=paladin --test-no-spawns --test-no-creatures --start-map=dungeon
##   script|film.gd|--map=new --class=paladin --test-no-spawns --test-no-creatures --start-map=dungeon2
## Pictures: OUT/own_<d1 | d2>_<alone | nine>_<place>.png; and it prints how many lamps are real there and what a frame takes.
const FOLK: PackedStringArray = ["cleric", "archer", "herbalist", "miner", "cleric", "archer", "herbalist", "miner"]
const FOES: Array[Vector2] = [Vector2(-3, -3), Vector2(6, 1), Vector2(-6, 2), Vector2(3, 5), Vector2(4, -4), Vector2(-9, 0), Vector2(0, 6)]  # tiles from him
const STAND: Array[Vector2] = [Vector2(-7, 1), Vector2(7, 1), Vector2(-2, 0), Vector2(2, 0), Vector2(-1, 2), Vector2(1, 2), Vector2(-3, 1.5), Vector2(3, 1.5),
	Vector2(-4, 0), Vector2(4, 0), Vector2(0, 3.5), Vector2(-2, -1.5), Vector2(2, -1.5), Vector2(-3, 3.5)]
var _main: Main
var _out: String = ""


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	if DisplayServer.get_name() == "headless" or _out.is_empty():
		await _wait(60)
		quit()
		return
	while not current_scene is Main or View3D.live == null:
		await process_frame
	_main = current_scene
	View3D.held = true
	await _wait(260)
	var delve: Deep3D = View3D.live.delve
	if delve == null:
		print("OWN this map has no finished picture here (its art is not in the build)")
		quit()
		return
	var tag: String = "d2" if delve.plan.second else "d1"
	var me: Player = _main.player
	_main.hud.visible = false
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var places: Array[Vector2] = _places(me.position, delve)
	var others: Array[Player] = []
	for nine: bool in [false, true]:
		if nine:
			for c: String in FOLK:
				others.append(_main.add_ally(c, false))
			await _wait(60)
		for i: int in places.size():
			await _set_up(places[i], others, nine)
			var gpu: float = 0.0
			for k: int in 60:
				await process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()) / 60.0
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/own_%s_%s_%d.png" % [_out, tag, "nine" if nine else "alone", i])
			print("OWN %s %s %d: %d lamps are real, his own %.2f, a frame %.2f ms" % [tag, "nine" if nine else "alone", i, delve.lamps.shining, delve.lamps.own.light_energy, gpu])
			_main.set_physics_process(true)
	quit()


func _set_up(at: Vector2, others: Array[Player], nine: bool) -> void:
	var arena: Arena = _main.arenas[_main.current_map]
	arena.heretics.clear()
	_put(_main.player, at)
	_main.camera.position = _main.player.position
	await _wait(30)
	var stood: int = 0
	for off: Vector2 in STAND if nine else FOES:
		var p: Vector2 = at + off * Config.TILE
		if stood == (others.size() if nine else 4) or not _clear(at, p):
			continue
		if nine:
			_put(others[stood], p)
		else:
			arena.spawn_heretic(p)
		stood += 1
	_main.combat_views[_main.current_map].sync(_main.players_on(_main.current_map))
	await _wait(6)
	_main.set_physics_process(false)  # nobody moves
	await _wait(60)


func _put(p: Player, at: Vector2) -> void:
	p.sim_position = at
	p.tick_from = at
	p.position = at.round()


## Nothing stands between the two.
func _clear(a: Vector2, b: Vector2) -> bool:
	return range(1, 13).all(func(i: int) -> bool: return Movement.can_stand(_main.current_world().data, a.lerp(b, i / 12.0)))


## Before the way in; the darkest and the brightest floor near it with room for a few.
func _places(home: Vector2, delve: Deep3D) -> Array[Vector2]:
	var dark: Vector2 = home
	var lit: Vector2 = home
	var least: float = INF
	var most: float = -1.0
	for y: int in range(-22, 23):
		for x: int in range(-26, 27):
			var p: Vector2 = Arena.spawn_feet(Vector2i(home) / Config.TILE + Vector2i(x, y))
			if p.distance_to(home) < 80.0 or not _clear(p - Vector2(48, 0), p + Vector2(48, 0)):
				continue
			var has: float = delve.lamps.floor_light(View3D.live.ground.at(p))
			if has < least:
				least = has
				dark = p
			if has > most:
				most = has
				lit = p
	return [home + Vector2(0, 26), dark, lit]


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame
