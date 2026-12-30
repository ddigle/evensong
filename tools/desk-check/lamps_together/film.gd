extends SceneTree
## Films the villagers going out to the lamps (LampHelp) at the altar's second step: the evening after which they will, as the last lamp is lit and the nearest
## says so; then the next one: the farmer's word by day, from the altar as they are on their way, and by the last one's lamp before, as and after it burns.
## Pictures: OUT/together_<n>_<what><tag>.png (--tag=<word>); words on stdout. For list.txt:
##   script|film.gd|--test-no-spawns --test-no-creatures --tag=oak
##   script|film.gd|--map=new --test-no-spawns --test-no-creatures --tag=river
var _out: String = ""
var _tag: String = ""
var _blind: bool = false
var _main: Main
var _n: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = "_" + arg.get_slice("=", 1)
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.player.local_input = false
	var d: WorldData = _main.world.data
	var p: WorldProgress = _main.world_progress()
	p.altar_tier = 2
	for e: EditLog.WorldEdit in Village.raise_edits(d, 2):
		_main.world.apply_edit(e)
	var altar: Vector2 = DungeonGen.arrival_below(Rect2i(d.altar_rect.position, d.altar_rect.size)) + Vector2(0.0, 1.5 * Config.TILE)
	p.day = _dry(d.world_seed, LampEvening.FROM_DAY)
	p.tales[LampHelp.KEY] = LampHelp.AFTER - 1
	await _wait(150)  # the houses come up
	_main.day_clock.set_ticks(LampEvening.FROM + 20 * 60)
	await _wait(30)
	_main.player.teleport(altar)
	await _wait(60)
	for i: int in _main.lamp_evening.waiting.duplicate() as Array[int]:
		_main._light_lamp(i)
		await _wait(8)
	await _wait(40)
	await _shot("promise")

	p.day = _dry(d.world_seed, p.day + 1)
	p.marks = 0
	_main.day_clock.set_ticks(LampEvening.FROM - 40 * 60)
	await _wait(8 * 60)  # the last evening's word has gone, and what this day has for them to say is found
	_main.put_test_hello(&"farmer")
	await _wait(80)
	await _shot("that_day")
	_main.player.teleport(altar)
	_main.day_clock.set_ticks(LampEvening.FROM - 60)
	await _wait(60 + 7 * 60)
	await _shot("on_their_way")
	var its: Array[LampHelp.Errand] = _main.lamp_evening.errands
	print("FILM errands %s" % [", ".join(its.map(func(e: LampHelp.Errand) -> String: return "%s:%d at %.1f s" % [e.id, e.lamp, (e.at - LampEvening.FROM) / 60.0]))])
	var last: LampHelp.Errand = its[-1]
	_main.player.teleport(_beside(d, _main.lamp_evening.posts[last.lamp].foot))
	await _till(last.at - 30)
	await _shot("there")
	await _till(last.at + 14)
	await _shot("burns")
	await _till(last.until + 60)
	await _shot("goes_on")
	_main.player.teleport(altar)
	for i: int in _main.lamp_evening.waiting.duplicate() as Array[int]:
		await _wait(8)
		_main._light_lamp(i)
	await _wait(40)
	await _shot("all")
	quit()


static func _dry(world_seed: int, from: int) -> int:
	var day: int = LampEvening.next(world_seed, from)
	while not Weather.rains(world_seed, day).is_empty() or Feast.on(world_seed, day):
		day = LampEvening.next(world_seed, day + 1)
	return day


## Four tiles from the lamp, where one can stand.
static func _beside(d: WorldData, foot: Vector2) -> Vector2:
	for i: int in 16:
		var at: Vector2 = foot + Vector2.from_angle(PI / 2.0 + TAU * i / 16.0) * 4.0 * Config.TILE
		if Movement.can_stand(d, at):
			return at
	return foot


func _till(tick: int) -> void:
	while _main.day_clock.ticks < tick:
		await physics_frame


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	_n += 1
	var at: Array = _main.folk.views.map(func(v: VillagerView) -> String: return "%s%s%s" % [v.id, Aim.feet_cell(v.position), " \"%s\"" % " ".join(v.bubble.lines) if v.bubble.talking() else ""])
	print("FILM %d %s tick=%d day=%d lit=%d/%d by=%s notes=%s | %s" % [_n, what, _main.day_clock.ticks - LampEvening.FROM, _main.world_progress().day, _main.lamp_evening.lit(), _main.lamp_evening.total,
		_main.lamp_evening.by, _main.hud._note_texts, " ".join(at)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/together_%d_%s%s.png" % [_out, _n, what, _tag])
