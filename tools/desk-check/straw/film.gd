extends SceneTree
## Films the farmer's scarecrow as each of the five weapons meets it, from the north edge of its wheat (combat/straw.gd): does the blade seem to touch it? For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --class=paladin --test-no-spawns --test-no-creatures --weather=clear
## Then an arrow from two tiles farther, and what is not told: his back to it.
## Pictures: OUT/straw_<sword | pickaxe | sickle | bow | holy_light | bow_far | away>_<a | b | c>.png: as the number is there, 4 and 14 ticks later (away: after the swing).
const KINDS: Array[StringName] = [&"sword_t2", &"pickaxe_t1", &"sickle_t1", &"bow_t1", &"holy_light_t1"]
var _out: String = ""
var _blind: bool = false
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.hud.set_process_input(false)  # the desktop's own mouse is not his
	await _wait(60)
	if Straw.foot(_main.world.data) == Vector2.INF:
		print("FILM this build has not the village's art: the farmer's new scarecrow is put there")
		_main.world.data.progress.tales[&"farmer"] = VillageTales.ENDS
	var north: Vector2 = Straw.foot(_main.world.data) + Vector2(0, -30)
	await _film(north)
	quit()


func _film(north: Vector2) -> void:
	for id: StringName in KINDS:
		await _use(String(Gear.base(id)), id, north, Vector2(0, 24))
	await _use("bow_far", &"bow_t1", north + Vector2(0, -32), Vector2(0, 60))
	await _use("away", &"sword_t2", north, Vector2(0, -24))


func _use(named: String, id: StringName, feet: Vector2, way: Vector2) -> void:
	var p: Player = _main.player
	p.inventory.slots[p.inventory.selected] = ItemStack.new(id, 1, 0)
	p.inventory.changed.emit()
	p.teleport(feet)
	p.test_aim = _on_it(feet) if named != "away" and Combat.attack_for(id).kind != Combat.Kind.MELEE else way
	_main.camera.follow()
	await _wait(100)  # the picture is dark at first where he is put
	Feel._live.played.clear()
	Input.action_press(&"use_item")
	await _wait(4)
	Input.action_release(&"use_item")
	var waited: int = 0
	while Feel._live.played.get(&"straw", 0) == 0 and waited < 70:
		await _wait(1)
		waited += 1
	print("FILM %s told=%d after %d ticks" % [named, Feel._live.played.get(&"straw", 0), waited + 4])
	await _shot(named + "_a")
	await _wait(4)
	await _shot(named + "_b")
	await _wait(10)
	await _shot(named + "_c")
	await _wait(60)


## The mouse on the scarecrow, for a shot from `feet`: that is aimed from where it is drawn, over his feet, which in the turned look is no way north of them.
func _on_it(feet: Vector2) -> Vector2:
	return Combat.body_centre(Straw.foot(_main.world.data)) - feet


func _wait(frames: int) -> void:
	for i: int in frames:
		await physics_frame


func _shot(named: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/straw_%s.png" % [_out, named])
