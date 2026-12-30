extends SceneTree
## Films an evening on which the village dances (Feast) and the heretics' procession comes (Procession). For list.txt, the oak village (the old map) and the
## river village (the new one):
##   script|film.gd|--seed=8 --test-altar-tier=2 --test-no-creatures --weather=clear --tag=oak
##   script|film.gd|--map=new --seed=8 --test-altar-tier=2 --test-no-creatures --weather=clear --tag=river
## Both by themselves, at their own pace, from dusk on: only the day is chosen (the first from the eleventh on that has both), and nobody else spawns.
## Pictures: OUT/<oak | river>_<near: they are on the last few tiles of their way | prays: the priest at prayer | dance: by the altar, the middle of a turn, while he does>.png.
## They never come by the dance itself: on 236 such evenings (40 seeds, both villages) he prayed 22 to 46 tiles off the altar, so no picture has both.
## The FILM lines say how far off the priest is from the altar and whether the villagers dance yet.
const NEAR_TILES: float = 7.0
var _out: String = ""
var _blind: bool = false
var _main: Main
var _tag: String = "oak"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	for a: String in OS.get_cmdline_user_args():
		_tag = a.trim_prefix("--tag=") if a.begins_with("--tag=") else _tag
	await _wait(60)
	var d: WorldData = _main.world.data
	_main.raise_village(true)
	await _wait(150)  # the houses come up
	var day: int = 11
	while not (Feast.on(d.world_seed, day) and Procession.comes(d.world_seed, day)):
		day += 1
	_main.world_progress().day = day
	_main.player.local_input = false
	var a: Arena = _main.arenas[Config.MAP_SURFACE]
	a.elite_rest = 0
	a.spawning = true  # or no procession is stepped either
	_main.day_clock.set_ticks(Config.DAY_TICKS - Config.DUSK_TICKS - 5)
	_stand(d.altar_center_px() + Vector2(0.0, 5.0 * Config.TILE))
	var march: Procession = a.procession
	while march.priest == null and _main.day_clock.ticks < Pilgrim.LEAVES:
		await _tick()
	print("FILM %s: day %d, they set out by tick %d (night began at %d)" % [_tag, day, _main.day_clock.ticks, Config.DAY_TICKS])
	while march.priest != null and march.priest.pos.distance_to(march.place) > NEAR_TILES * Config.TILE:
		await _tick()
	if march.priest == null:
		print("FILM %s: no priest came" % _tag)
		quit()
		return
	_stand(march.place + march.place.direction_to(d.altar_center_px()) * 4.0 * Config.TILE)
	await _wait(10)
	await _shot("near")
	while march.priest != null and march.prayed < 60:
		await _tick()
	await _wait(60)
	await _shot("prays")
	_stand(d.altar_center_px() + Vector2(0.0, 5.0 * Config.TILE))
	var turn: int = ceili((_main.day_clock.ticks + 60 - Feast.TURNS_FROM) / float(Feast.TURN_TICKS))
	await _till(Feast.TURNS_FROM + turn * Feast.TURN_TICKS + Feast.round_ticks() / 2)
	await _shot("dance")
	quit()


## He stands at the free place nearest to `at`.
func _stand(at: Vector2) -> void:
	for far: int in 12:
		for t: int in 16:
			var feet: Vector2 = at + Vector2(far * 8.0, 0.0).rotated(TAU * t / 16.0)
			if Movement.can_stand(_main.world.data, feet):
				_main.player.teleport(feet)
				_main.camera.follow()
				return


func _shot(what: String) -> void:
	var march: Procession = _main.arenas[Config.MAP_SURFACE].procession
	var altar: Vector2 = _main.world.data.altar_center_px()
	print("FILM %s_%s: tick=%d dance=%s priest=%s of the altar, %s of his place, guards=%d, notes=%s" % [_tag, what, _main.day_clock.ticks,
		_main.feast and Feast.much(_main.day_clock.ticks) > 0.0, "%.1f tiles" % (march.priest.pos.distance_to(altar) / Config.TILE) if march.priest != null else "-",
		"%.1f tiles" % (march.priest.pos.distance_to(march.place) / Config.TILE) if march.priest != null else "-", march.guards.size(), _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _tag, what])


func _till(ticks: int) -> void:
	while _main.day_clock.ticks < ticks:
		await _tick()


## One tick: nobody else comes, and he is not struck down.
func _tick() -> void:
	_main.arenas[Config.MAP_SURFACE].spawn_timer = -100000
	_main.player.vitals.hp = Config.PLAYER_HP_MAX
	await physics_frame


func _wait(n: int) -> void:
	for i: int in n:
		await _tick()
