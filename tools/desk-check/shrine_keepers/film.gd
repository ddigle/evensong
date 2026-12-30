extends SceneTree
## Films a shrine and who keep it (ShrineWatch, ShrineWard, Ward3D): as it stands, as it cries, with all of them up and with fewer and fewer while the player
## strikes it, and the last one back about it after he was lured off. A small one of the surface, by day and by night, then with none left; then another
## broken with its three up, who stand stunned. The heretics' altar in the first dungeon (--start-map=dungeon) is broken with the last one up.
## For list.txt. Pictures: OUT/<day | night | altar | oldaltar>_<alone | cries | three | two | one | back | none | broken>.png
const NAMES: Array[String] = ["one", "two", "three", "four"]

var _out: String = ""
var _blind: bool = false
var _main: Main
var _time: String = "day"
var _at: Rect2i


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
	var below: bool = _main.current_map == Config.MAP_DUNGEON
	_time = ("altar" if DungeonSet.of(a.data.size) == DungeonSet.WIDE else "oldaltar") if below else "night" if a.night_now() else "day"
	if not below:
		a.spread.sources[a.spread.standing_shrines()[-1]].hp = 0  # not the world's first any more
	_at = ShrineWatch.stones(a)[0]
	a.spawn_timer = -100000  # nobody else comes
	a.hauler = null
	a.mark = null
	a.heretics.clear()
	var p: Player = _main.player
	var far: Vector2 = p.sim_position if below else _beside(a, 26.0 * Config.TILE)
	var near: float = (_at.size.y / 2.0 + 0.9) * Config.TILE
	p.teleport(_beside(a, near))
	await _shot("alone", 90)
	_strike(a, 10)
	await _shot("cries", 30)
	var most: int = (Config.WATCH_ALTAR if below else Config.WATCH).size()
	for n: int in range(most, 0, -1):
		while _up(a).size() < n and (n < most or a.watch.posts[_at.position].came.size() < most):
			await _tick(p)
		await _wait(20)
		_strike(a, 2)
		await _shot(NAMES[n - 1], 4)
		if n > 1:
			a.hit_heretic(_up(a)[0], 9999, p.get_instance_id())
	p.teleport(far)
	await _wait(600)
	p.teleport(_beside(a, (_at.size.y / 2.0 + 5.0 if below else 9.0) * Config.TILE))
	await _shot("back", 6)
	p.teleport(_beside(a, near))
	if not below:
		a.hit_heretic(_up(a)[0], 9999, p.get_instance_id())
		await _wait(60)
		_strike(a, 2)
		await _shot("none", 4)
		a.heretics.clear()
		_at = ShrineWatch.stones(a)[1]
		p.teleport(_beside(a, near))
		await _wait(60)
		_strike(a, 10)
		while _up(a).size() < most:
			await _tick(p)
	await _wait(60)
	_strike(a, 1000)
	await _shot("broken", 40)
	print("FILM %s done" % _time)
	quit()


func _strike(a: Arena, amount: int) -> void:
	var edits: Array[EditLog.WorldEdit] = a.damage_shrine(amount)
	for i: int in a.spread.sources.size() if a.spreading() else 0:
		if a.spread.sources[i].rect == _at:
			edits = a.damage_ash_shrine(i, amount)
	_main.current_world().apply_edits(edits)
	for e: EditLog.WorldEdit in edits:
		_main._log_edit(e)  # as the game says that it broke


func _up(a: Arena) -> Array[HereticSim]:
	return a.heretics.filter(func(h: HereticSim) -> bool: return h.alive() and h.keeper)


## Ground about `off` px from the shrine, before it if there is any.
func _beside(a: Arena, off: float) -> Vector2:
	for k: int in 64:
		var to: Vector2 = ShrineWatch.middle(_at) + Vector2(0, off).rotated(TAU / 64.0 * ((k + 1) / 2) * (1 if k % 2 == 0 else -1))
		if Movement.can_stand(a.data, to):
			return to
	return ShrineWatch.middle(_at)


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
