extends SceneTree
## Films the edge of ground taken back (Rite3D.show_edge, take_back): the faint line round the broken shrine while ash is left, the light that runs along it
## as the last goes, all of it lit, and gone again. For list.txt:
##   script|film.gd|--village=oak --seed=8 --class=paladin --test-no-spawns --test-no-creatures --test-no-spread --tag=line
## --faint=<0..1>: how bright the line is till then (0: none). --ash=<0..1>: how bright along what has ash yet (none given: no brighter). --night. --foe: one
## comes as the light runs, and it goes. Pictures: OUT/<n>_<what>_<tag>.png.
var _out: String = ""
var _blind: bool = false
var _main: Main
var _tag: String = ""
var _n: int = 0
var _night: bool = false
var _foe: bool = false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = "_" + arg.get_slice("=", 1)
		elif arg.begins_with("--faint="):
			Rite3D.edge_faint = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--ash="):
			Rite3D.edge_ash = arg.get_slice("=", 1).to_float()
		elif arg == "--night":
			_night = true
		elif arg == "--foe":
			_foe = true
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	var p: Player = _main.player
	p.local_input = false
	await _wait(30)
	_main.day_clock.set_ticks((11 if _night else 3) * 60 * 60)
	var d: WorldData = _main.world.data
	var at: Vector2i = d.footprints(WorldData.PLACEABLE_ASH_SHRINE)[0].position
	_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_ASH_SHRINE_BROKEN))
	p.inventory.slots[0] = ItemStack.new(Purify.HOLY_WATER, 3, 0)
	p.action_slot = 0
	p.teleport(Villagers.feet(at + Vector2i(0, 1)))
	await _wait(150)
	await _shot("ash_all_there", at)
	_main.holy_water_impact(p, at)
	await _wait(100)
	await _shot("some_gone", at)
	for middle: Vector2i in [at + Vector2i(-1, -1), at + Vector2i(1, 1)] as Array[Vector2i]:
		p.teleport(Villagers.feet(middle + Vector2i.DOWN))
		await _wait(5)
		_main.holy_water_impact(p, middle)
	p.teleport(Villagers.feet(at + Vector2i(0, 1)))
	for sec: float in [0.7, 0.5, 0.35, 0.6] as Array[float]:  # the cleansing's wave, a third round, two thirds, all of it
		await create_timer(sec).timeout
		if _foe and _n == 3:
			_main.arena_here().spawn_heretic(p.sim_position + Vector2(50, 10), HereticSim.KNIFE)
		await _shot("runs", at)
	await _wait(120)
	await _shot("gone", at)
	quit()


func _shot(what: String, at: Vector2i) -> void:
	_n += 1
	print("FILM %d_%s: left=%d ring=%s back=%s row=%s notes=%s" % [_n, what, Reclaimed.ash_left(_main.world.data, at), _main.ash_ring, _main.ash_back,
		_main.hud.next_hint, _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%d_%s%s.png" % [_out, _n, what, _tag])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
