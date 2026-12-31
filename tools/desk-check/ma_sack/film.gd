extends SceneTree
## A bloated one that comes to him and bursts, in the turned look and in the other: before him, beside him and behind him, on the open ground south of the river
## village and in the second dungeon; then a root there that spits at him from two sides, the ground breaking open, pools
## that are cleansed and a fire put out.
## OUT/<ma | was>_<land | deep>_<where he burst | spit_aside | spit_up | dug | clear.. | doused>_<ticks after>.png
const FIELD: Vector2i = Vector2i(60, 74)
const FROM: Dictionary[String, Vector2] = {"before": Vector2(0.2, 1.0), "beside": Vector2(1.0, 0.1), "behind": Vector2(-0.3, -1.0)}
var _main: Main
var _look: String


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	_look = "ma" if MapCam.now.dotted else "was"
	await _wait(120)
	await _bursts("land", Arena.spawn_feet(FIELD))
	_main.travel(Config.MAP_DUNGEON2)
	await _wait(200)
	var open: Vector2 = _open_place()
	await _bursts("deep", open)
	await _spits("spit_aside", open, Vector2(1.0, 0.15))
	await _spits("spit_up", open, Vector2(-0.5, 1.0))
	var aside: Vector2 = open + MapCam.now.on_map(Vector2(1.0, 0.6)) * 34.0
	_main.arena_here().heretics.clear()
	_main.arena_here().pools.clear()
	await _wait(20)
	for one: Array in [["dug", Arena.BurstKind.ROOT_DUG, 16.0], ["clear16", Arena.BurstKind.POOL_CLEAN, 16.0], ["clear22", Arena.BurstKind.POOL_CLEAN, 22.0],
			["clear34", Arena.BurstKind.POOL_CLEAN, 34.0], ["doused", Arena.BurstKind.FIRE_OUT, 20.0]] as Array[Array]:
		var kind: int = one[1]
		var radius: float = one[2]
		_main.arena_here().add_burst(kind, aside, radius)
		await _films("deep_%s" % one[0], 20)
	print("EVENSONG_FILM done")
	quit()


## The nearest place to where he came down with open floor for four tiles round it.
func _open_place() -> Vector2:
	var from: Vector2i = Aim.cell_of(_main.player.position)
	for far: int in range(4, 40):
		for y: int in range(-far, far + 1):
			for x: int in range(-far, far + 1):
				if maxi(absi(x), absi(y)) == far and _open(from + Vector2i(x, y)):
					return Arena.spawn_feet(from + Vector2i(x, y))
	return _main.player.position


func _open(c: Vector2i) -> bool:
	for y: int in range(-3, 4):
		for x: int in range(-3, 4):
			if not Arena.terrain_can_stand(_main.player.data, Arena.spawn_feet(c + Vector2i(x, y))):
				return false
	return true


func _bursts(where: String, at: Vector2) -> void:
	var p: Player = _main.player
	p.local_input = false
	print("EVENSONG_FILM %s %s stands %s" % [_look, where, Arena.terrain_can_stand(p.data, at)])
	p.teleport(at)
	await _wait(200)
	p.tick_controls(Vector2i.ZERO, at + MapCam.now.on_map(Vector2(1.0, 1.0)) * 60.0, true, false, false, 1.0 / 60.0, false)
	var a: Arena = _main.arena_here()
	for from: String in FROM:
		a.heretics.clear()
		a.pools.clear()
		await _wait(20)
		a.spawn_heretic(at + MapCam.now.on_map(FROM[from]).normalized() * 40.0, HereticSim.BLOATED)
		var waited: int = 0
		while not a.bursts.any(func(b: Arena.Burst) -> bool: return b.kind == Arena.BurstKind.BODY_BURST) and waited < 600:
			waited += 1
			await _wait(1)
		print("EVENSONG_FILM %s %s bursts after %d" % [where, from, waited])
		await _films("%s_%s" % [where, from], 26)


func _spits(what: String, at: Vector2, from: Vector2) -> void:
	var a: Arena = _main.arena_here()
	a.heretics.clear()
	a.pools.clear()
	await _wait(20)
	a.spawn_heretic(at + MapCam.now.on_map(from).normalized() * 72.0, HereticSim.ROOT)
	var h: HereticSim = a.heretics[-1]
	h.attack_dir = (Combat.body_point(at) - Combat.body_point(h.pos)).normalized()
	await _wait(40)
	a._spit(h)
	await _films("deep_" + what, 56)


func _films(what: String, ticks: int) -> void:
	for t: int in ticks:
		if t % 2 == 0:
			await _shot("%s_%02d" % [what, t])
		await _wait(1)


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().get_region(Rect2i(560, 240, 800, 600)).save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _look, what])


func _wait(n: int) -> void:
	for i: int in n:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame
