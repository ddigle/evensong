extends SceneTree
## Films what the farmer says as somebody tries weapons on his scarecrow (StrawWord): the first blow of a day, then a better sword after it, and on the next day
## a worse one. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=9000 --test-no-spawns --test-no-creatures
##   script|film.gd|--village=oak --seed=8 --time=9000 --test-no-spawns --test-no-creatures --tag=oak
## Pictures: OUT/straw<tag>_<day>_<first | better | worse>.png; the words on stdout.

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
	while _main.folk == null or _main.visit == null:
		await physics_frame
	_main.world_progress().tales[&"farmer"] = VillageTales.ENDS  # the new one: the river village's old one is a part of its scene, which only a window has
	await _wait(60)
	var at: Vector2 = Straw.foot(_main.world.data)
	var feet: Vector2 = at + Vector2(0, -30) if Movement.can_stand(_main.world.data, at + Vector2(0, -30)) else at + Vector2(-20, 0)
	print("FILM straw at %s, he at %s" % [at, feet])
	for day: int in [4, 5]:
		_main.world_progress().day = day
		await _strike(&"sword_t1" if day == 4 else &"sword_t2", at, feet)
		await _shot("%d_first" % day)
		await _wait(420)  # that is read
		await _strike(&"sword_t2" if day == 4 else &"sword_t1", at, feet)
		await _shot("%d_%s" % [day, "better" if day == 4 else "worse"])
		await _wait(420)
	quit()


## The farmer is by his field and has said hello; then one blow with `id` from `feet`.
func _strike(id: StringName, at: Vector2, feet: Vector2) -> void:
	var p: Player = _main.player
	p.teleport(feet + Vector2(0, -400))
	for ticks: int in range(6000, 32000, 900):
		_main.day_clock.set_ticks(ticks)
		await _wait(40)
		if _main.folk.can_say(&"farmer", feet, 5.5 * Config.TILE):
			break
	_main.hello.met(&"farmer", _main.visit.today)
	p.inventory.slots[p.inventory.selected] = ItemStack.new(id, 1, 0)
	p.inventory.changed.emit()
	p.teleport(feet)
	p.test_aim = at - feet
	_main.camera.follow()
	await _wait(40)
	var before: int = _main.combat_views[Config.MAP_SURFACE].straw.shown
	Input.action_press(&"use_item")
	await _wait(4)
	Input.action_release(&"use_item")
	for i: int in 90:
		await physics_frame
		if _main.combat_views[Config.MAP_SURFACE].straw.shown > before:
			break
	await _wait(12)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	var words: String = ""
	for v: VillagerView in _main.folk.views:
		if v.id == &"farmer" and v.bubble.talking():
			words = " ".join(v.bubble.lines)
	print("FILM straw%s %s: %s" % [_tag, what, words])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/straw%s_%s.png" % [_out, _tag, what])
