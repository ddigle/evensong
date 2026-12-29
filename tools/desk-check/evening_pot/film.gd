extends SceneTree
## Films the evening's pot (EveningPot): the day's last request brought, the pot and the crystal at dusk with the soup's line under the bars, and the same deep in
## the night. For list.txt, once for each village:
##   script|film.gd|--map=new --seed=9 --time=9000 --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/pot_<village>_<served | hung | night>.png
var _out: String = ""
var _blind: bool = false
var _main: Main
var _name: String = ""


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	while _main.folk == null:
		await physics_frame
	var me: Player = _main.player
	me.local_input = false
	_name = str(Village.Kind.keys()[Village.kind_of(_main.world.data)]).to_lower()
	_main.day_clock.pinned = false
	var p: WorldProgress = _main.world_progress()
	await _wait(120)
	for id: StringName in VillagerTalk.IDS:
		p.serve(id)
	var before: Vector2i = EveningPot.places(_main.world.data)[0]
	me.teleport(Villagers.feet(before + Vector2i(-1, 1)))
	me.aim_sector = Aim.sector(Vector2(1, -1))
	_main.camera.follow()
	await _wait(30)
	await _shot("served")
	_main.hud._note_until.fill(1)
	_main.day_clock.set_ticks(EveningPot.FROM - 30)
	await _wait(120)
	await _shot("hung")
	_main.hud._note_until.fill(1)
	_main.day_clock.set_ticks(Config.DAY_TICKS + Config.NIGHT_TICKS / 2)
	await _wait(120)
	await _shot("night")
	quit()


func _shot(name: String) -> void:
	var lies: Array = _main.world.data.drops.values().filter(func(d: WorldData.Drop) -> bool: return Element.CRYSTALS.has(d.item))
	print("FILM pot_%s_%s: notes=%s | signs=%s | pot=%s | crystals=%s | me=%s" % [_name, name, " / ".join(_main.hud._note_texts), _main.hud.signs().map(func(s: Array) -> String: return str(s[0])),
		is_instance_valid(_main.evening_pot.view), lies.map(func(d: WorldData.Drop) -> String: return "%s %s" % [d.item, d.cell()]), Aim.feet_cell(_main.player.sim_position)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/pot_%s_%s.png" % [_out, _name, name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
