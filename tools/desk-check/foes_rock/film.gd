extends SceneTree
## --look=ma --test-room=ambush2: the rock foes bring down (Arena._crack_rock). In the ambush's room with nobody else about: a flagellant runs into the wall to the
## north and to the east, then a bloated one bursts by the wall to the west and to the south. OUT/<run_north | run_east | burst_west | burst_south>_<before | 00 | 04 | 08 | 12 | 20 | 45>.png,
## the ticks since it ran into the wall, or burst.
const TICKS: Array[int] = [0, 4, 8, 12, 20, 45]
var _out: String = ""
var _blind: bool = false
var _kept: Dictionary[String, Image] = {}  # written at the end: writing one holds the game up, and the ticks it owes then run all at once
var _main: Main
var _stands: Vector2 = Vector2.INF


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	if View3D.live == null:
		_main.add_child(View3D.new(_main))
	while View3D.live == null or _main.arena_here() == null or _main.arena_here().ambush == null:
		await process_frame
	var a: Arena = _main.arena_here()
	var room: Rect2i = a.ambush.places[0].floor
	a.ambush = null  # nobody comes
	a.spawning = false
	await _scene(a, "run_north", room, Vector2i.UP)
	await _scene(a, "run_east", room, Vector2i.RIGHT)
	await _scene(a, "burst_west", room, Vector2i.LEFT)
	await _scene(a, "burst_south", room, Vector2i.DOWN)
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	print("FILM done")
	quit()


func _scene(a: Arena, name: String, room: Rect2i, way: Vector2i) -> void:
	a.heretics.clear()
	a.pools.clear()
	var edge: Vector2i = room.get_center()
	for off: int in [0, 2, -2, 4, -4] as Array[int]:  # not through a doorway
		edge = room.get_center() + Vector2i(way.y, way.x) * off
		while not Movement.is_blocked(a.data, edge + way):
			edge += way
		if room.grow(1).has_point(edge):
			break
	var rock: Vector2i = Walls.owner_of(a.data, edge + way)
	var near: Vector2 = Arena.spawn_feet(edge)
	var aside: Vector2 = Arena.spawn_feet(edge - way * 3 + Vector2i(way.y, -way.x).abs() * 3)
	var runs: bool = name.begins_with("run")
	var stat: String = "charge_walls" if runs else "bodies_burst"
	_stands = near - Vector2(way) * 4.0 if runs else aside
	await _wait(3)
	var h: HereticSim = a.spawn_heretic(near - Vector2(way) * (44.0 if runs else 6.0), HereticSim.FLAGELLANT if runs else HereticSim.BLOATED)
	if runs:
		while not h.telegraphing():
			await _wait(1)
		_stands = aside
	else:
		a.stun_heretic(h, 1000)  # it stays there
		await _wait(20)
		a.hit_heretic(h, 9999, _main.player.get_instance_id())
	await _wait(10)
	await _shot(name + "_before", a, rock)
	var were: int = a.stat(stat)
	for i: int in 400:
		if a.stat(stat) > were:
			break
		await _wait(1)
	var at: int = 0
	for t: int in TICKS:
		await _wait(t - at)
		at = t
		await _shot("%s_%02d" % [name, t], a, rock)


## So many ticks on; nobody is hurt or moved.
func _wait(ticks: int) -> void:
	for i: int in ticks:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		_main.player.vitals.invuln_ticks = 6
		if _main.player.sim_position.distance_to(_stands) > 1.0:
			_main.player.teleport(_stands)
		await physics_frame


func _shot(name: String, a: Arena, rock: Vector2i) -> void:
	await process_frame
	var foe: HereticSim = a.heretics[0] if not a.heretics.is_empty() else null
	print("FILM %s rock %s %s, felled %d, drops %s, foe %s" % [name, rock, "stands" if Walls.is_wall(a.data, rock) else "is down", a.stat("rock_felled"),
		a.data.drops.values().map(func(d: WorldData.Drop) -> String: return "%s %s%s" % [d.item, d.pos / Config.TILE, " IN A WALL" if Movement.is_blocked(a.data, d.pos / Config.TILE) else ""]), foe.describe() if foe != null else "-"])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	_kept[name] = root.get_texture().get_image()
