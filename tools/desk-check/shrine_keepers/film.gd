extends SceneTree
## Films a small shrine of the surface and who keep it (ShrineWatch, ShrineWard): as it stands, as it cries, with three, two and one of them up while the player
## strikes it, the last one back about it after he was lured off, and with none left; then another shrine broken with its three up, who stand stunned. For
## list.txt: by day and by night. Pictures: OUT/<time>_<alone | cries | three | two | one | back | none | broken>.png
var _out: String = ""
var _blind: bool = false
var _main: Main
var _time: String = "day"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(60)
	var a: Arena = _main.arena_here()
	_time = "night" if a.night_now() else "day"
	var up: Array[int] = a.spread.standing_shrines()
	a.spread.sources[up[-1]].hp = 0  # not the world's first any more
	var i: int = up[0]
	var s: CorruptionSpread.Source = a.spread.sources[i]
	a.spawn_timer = -100000  # nobody else comes
	a.heretics.clear()
	var p: Player = _main.player
	p.teleport(_beside(a, s.centre_px(), 1.4 * Config.TILE))
	await _shot("alone", 90)
	a.damage_ash_shrine(i, 10)
	await _shot("cries", 30)
	for n: int in 3:
		while _up(a).size() < 3 - n and (n > 0 or a.watch.posts[i].came.size() < 3):
			await _tick(p)
		await _wait(20)
		a.damage_ash_shrine(i, 2)
		await _shot((["three", "two", "one"] as Array[String])[n], 4)
		if n < 2:
			a.hit_heretic(_up(a)[0], 9999, p.get_instance_id())
	p.teleport(_beside(a, s.centre_px(), 26.0 * Config.TILE))
	await _wait(600)
	p.teleport(_beside(a, s.centre_px(), 9.0 * Config.TILE))
	await _shot("back", 6)
	p.teleport(_beside(a, s.centre_px(), 1.4 * Config.TILE))
	a.hit_heretic(_up(a)[0], 9999, p.get_instance_id())
	await _wait(60)
	a.damage_ash_shrine(i, 2)
	await _shot("none", 4)
	a.heretics.clear()
	p.teleport(_beside(a, a.spread.sources[up[1]].centre_px(), 1.4 * Config.TILE))
	await _wait(60)
	a.damage_ash_shrine(up[1], 10)
	while _up(a).size() < 3:
		await _tick(p)
	await _wait(60)
	_main.current_world().apply_edits(a.damage_ash_shrine(up[1], 1000))
	await _shot("broken", 40)
	print("FILM %s done" % _time)
	quit()


func _up(a: Arena) -> Array[HereticSim]:
	return a.heretics.filter(func(h: HereticSim) -> bool: return h.alive() and h.keeper)


## Ground about `off` px from `at`, below it if there is any.
static func _beside(a: Arena, at: Vector2, off: float) -> Vector2:
	for k: int in 64:
		var to: Vector2 = at + Vector2(0, off).rotated(TAU / 64.0 * ((k + 1) / 2) * (1 if k % 2 == 0 else -1))
		if Movement.can_stand(a.data, to):
			return to
	return at


func _tick(p: Player) -> void:
	if p.vitals.hp < Config.PLAYER_HP_MAX / 2:
		p.vitals.hp = Config.PLAYER_HP_MAX  # seldom: it shows as healing
	await physics_frame


func _wait(ticks: int) -> void:
	for t: int in ticks:
		await _tick(_main.player)


func _shot(what: String, ticks: int) -> void:
	await _wait(ticks)
	var a: Arena = _main.arena_here()
	print("FILM %s_%s up=%d notes=%s" % [_time, what, _up(a).size(), _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _time, what])
