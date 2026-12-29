extends SceneTree
## Films the cleric's window getting a fallen friend up from afar (● R116). For list.txt:
##   script|film.gd|--class=cleric --test-choice --test-ally=paladin:down,archer:down --test-no-spawns --test-no-creatures --weather=clear --bot=wait:99999
## Two friends lie 5 tiles off. Pictures, OUT/raise_<what>.png: "gold" the ring round the one it would get up, "grey" round one who has not that long
## left, then the ticks since the cast: his bar fills, at 180 he gets up.
const AT: PackedInt32Array = [30, 90, 150, 178, 184, 200, 230]
var _out: String = ""
var _blind: bool = false
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).bot == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(60)
	var p: Player = _main.player
	p.skills.choice = Skills.ROSE_WINDOW
	var near: Player = _main.allies[0]
	var way: Vector2 = Vector2.ZERO
	for i: int in 16:  # open ground to lie on
		var to: Vector2 = Vector2.from_angle(i * TAU / 16.0)
		if way == Vector2.ZERO and [80.0, 104.0].all(func(far: float) -> bool:
				return Movement.can_stand(p.data, p.sim_position + to * far) and Combat.ground_clear(p.data, p.sim_position, p.sim_position + to * far)):
			way = to
	near.teleport(p.sim_position + way * 80.0)
	_main.allies[1].teleport(p.sim_position + way * 104.0)
	var over: Vector2i = Vector2i((near.sim_position / Config.TILE).floor())
	_main.bot.parse("aimat:%d,%d;wait:99999" % [over.x, over.y])
	await _wait(80)
	await _shot("gold")
	for who: Player in _main.allies:
		who.vitals.life_ticks = Config.DOWN_TICKS - 120
	await _wait(6)
	await _shot("grey")
	for who: Player in _main.allies:
		who.vitals.life_ticks = 300
	_main.bot.parse("aimat:%d,%d;wait:4;skill:3;wait:99999" % [over.x, over.y])
	var a: Arena = _main.arena_here()
	while a.casts.list.is_empty():
		await physics_frame
	var c: ChoiceCasts.Cast = a.casts.list[0]
	for at: int in AT:
		while c.age < at and a.casts.list.has(c):
			await physics_frame
		await _shot(str(at))
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	var up: Array = _main.allies.map(func(q: Player) -> String: return "%s hp %d" % [Vitals.Life.keys()[q.vitals.life], q.vitals.hp])
	print("FILM raise_%s: %s ring %s dim %s" % [what, up, _main.raise_mark.visible, _main.raise_mark.dim])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/raise_%s.png" % [_out, what])
