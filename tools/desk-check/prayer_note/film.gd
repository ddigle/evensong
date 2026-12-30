extends SceneTree
## Films the notes of the top right while a prayer is under way: a long one lies under the nine lamps, the arrow and the turn's words (Hud.notes_at), whether
## it is his turn or another's; and before it what F says to a cleric whose faith does not reach. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=night --class=cleric --test-ally=paladin,archer --test-pray=c,c --test-resource=12 --test-no-spawns --test-no-creatures
## Pictures: OUT/prayer_<short | mine | theirs>.png
var _out: String = ""
var _blind: bool = false
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(120)
	var r: Rect2i = _main.world.data.altar_rect
	var p: Player = _main.player
	p.local_input = false
	var at: Array[Vector2i] = [Vector2i(r.position.x + 1, r.end.y), Vector2i(r.position.x - 1, r.end.y), Vector2i(r.end.x, r.end.y)]
	p.teleport(Arena.spawn_feet(at[0]))
	p.aim_sector = Aim.Sector.SOUTH
	for i: int in mini(_main.allies.size(), 2):
		_main.allies[i].teleport(Arena.spawn_feet(at[i + 1]))
	await _wait(5)
	p.aim_sector = Aim.Sector.SOUTH
	await _wait(2)
	await _shot("short")
	p.skills.resource = 100
	_main.bot = NetBot.new()
	_main.bot.parse("wait:2;pray;answer:auto")
	for mine: bool in [true, false]:
		var ticks: int = 0
		while (_main.hud.prayer_dir < 0 if mine else _main.hud.prayer_turn.is_empty()) and ticks < 3000:
			ticks += 1
			await physics_frame
		_main.hud.note(NamesKo.ALTAR_TOP, Config.NOTE_GOAL_MS)
		_main.hud.warn(NamesKo.friend_down("archer"), Config.NOTE_GOAL_MS)
		await _wait(2)
		await _shot("mine" if mine else "theirs")
	quit()


func _shot(what: String) -> void:
	print("FILM prayer_%s: phase=%d turn=%d F=%s | lamps=%s notes at %s" % [what, _main.prayer.phase, _main.prayer.turn, _main.prompt_for(_main.player), _main.hud.prayer_lamps,
		_main.hud.notes_at()])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/prayer_%s.png" % [_out, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
