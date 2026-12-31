extends SceneTree
## Films ground taken back round a broken shrine (Reclaimed): the row as he stands by it with ash all round, with some of it gone, the word as the last goes,
## the morning's word by the altar, and what came up there. For list.txt:
##   script|film.gd|--map=new --seed=8 --class=paladin --test-no-spawns --test-no-creatures --test-no-spread --tag=oak
## Pictures: OUT/<n>_<what><tag>.png (--tag=<word>).
var _out: String = ""
var _blind: bool = false
var _main: Main
var _tag: String = ""
var _n: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = "_" + arg.get_slice("=", 1)
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	var p: Player = _main.player
	p.local_input = false
	await _wait(30)
	_main.day_clock.set_ticks(3 * 60 * 60)
	var d: WorldData = _main.world.data
	var home: Vector2 = p.sim_position
	var at: Vector2i = d.footprints(WorldData.PLACEABLE_ASH_SHRINE)[0].position
	_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_ASH_SHRINE_BROKEN))
	p.inventory.slots[0] = ItemStack.new(Purify.HOLY_WATER, 3, 0)
	p.action_slot = 0
	p.teleport(Villagers.feet(at + Vector2i(0, 1)))
	await _wait(150)
	await _shot("all_there", at)
	_main.holy_water_impact(p, at)
	await _wait(60)
	await _shot("some_gone", at)
	for middle: Vector2i in [at + Vector2i(-1, -1), at + Vector2i(1, 1)] as Array[Vector2i]:
		p.teleport(Villagers.feet(middle + Vector2i.DOWN))
		await _wait(5)
		_main.holy_water_impact(p, middle)
	await _wait(60)
	await _shot("taken_back", at)
	p.teleport(home)
	_main.day_clock.set_ticks(DayClock.cycle() - 5)
	await _wait(30)
	for i: int in 3000:
		if Array(_main.hud._note_texts).any(func(t: String) -> bool: return t.begins_with("되찾은 터에")):  # the morning's words come one by one
			break
		await physics_frame
	await _wait(20)
	await _shot("told", at)
	_main.day_clock.set_ticks(3 * 60 * 60)
	p.teleport(Villagers.feet(at + Vector2i(0, 3)))
	await _wait(90)
	await _shot("grown", at)
	quit()


func _shot(what: String, at: Vector2i) -> void:
	_n += 1
	print("FILM %d_%s: day=%d me=%s shrine=%s left=%d lying=%s row=%s|%s notes=%s" % [_n, what, _main.world_progress().day, Aim.feet_cell(_main.player.sim_position), at,
		Reclaimed.ash_left(_main.world.data, at), Reclaimed.lying(_main.world.data, at), _main.hud.next_step, _main.hud.next_hint, _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%d_%s%s.png" % [_out, _n, what, _tag])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
