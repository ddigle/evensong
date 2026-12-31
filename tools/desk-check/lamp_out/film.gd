extends SceneTree
## Films a lantern of the pilgrims' road put out by night (WorldData.PLACEABLE_LANTERN_OUT): lit, out beside one that burns, lit again by F, and all of them after
## the dawn. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=night --test-road=3 --test-altar-tier=1 --test-no-spawns --test-no-creatures --weather=clear
##   script|film.gd|--village=oak --seed=8 --time=night --test-road=3 --test-altar-tier=1 --test-no-spawns --test-no-creatures --weather=clear --tag=oak
## Pictures: OUT/lampout<tag>_<lit | out | relit | dawn>.png; what the tiles hold and the notes on stdout.

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _tag: String = ""


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			_tag = "_" + a.trim_prefix("--tag=")
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(120)
	var d: WorldData = _main.world.data
	_main.day_clock.pinned = false
	_main.world_progress().day = 5  # no pilgrim's
	_main.day_clock.set_ticks(Config.DAY_TICKS + 3600)
	var lamps: Array = PilgrimRoad.posts(d).filter(func(p: PilgrimRoad.Post) -> bool: return p.lamp.x >= 0).map(func(p: PilgrimRoad.Post) -> Vector2i: return p.lamp)
	if lamps.is_empty():
		print("FILM lampout%s: no lamp stands" % _tag)
		quit()
		return
	var at: Vector2i = lamps[0]
	_main.player.teleport(Arena.spawn_feet(at + Vector2i(1, 0)))
	_main.camera.follow()
	await _wait(120)
	await _shot("lit", lamps)
	_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_LANTERN_OUT))
	await _wait(60)
	await _shot("out", lamps)
	_main.toggle_door(at)
	await _wait(60)
	await _shot("relit", lamps)
	for c: Vector2i in lamps:
		_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN_OUT))
	_main.day_clock.set_ticks(DayClock.cycle() - 2)
	await _wait(120)
	await _shot("dawn", lamps)
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String, lamps: Array) -> void:
	print("FILM lampout%s %s: %s, %s" % [_tag, what, lamps.map(func(c: Vector2i) -> String:
		return WorldData.PLACEABLE_NAMES[_main.world.data.get_value(WorldData.Layer.PLACEABLE, c)]), _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/lampout%s_%s.png" % [_out, _tag, what])
