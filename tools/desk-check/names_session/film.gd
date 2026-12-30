extends SceneTree
## Films a name of deeds as friends see it (docs/design/gear-late.md, "철 무기의 이름"), on the host's screen and on a client's at the same time: both gain one
## a few ticks apart, each hears of the other's in one line, and the pause menu's list has both. For list.txt, two lines that start together:
##   script|film.gd|--host=24673 --net-start=1 --class=miner --test-no-spawns --test-no-creatures --weather=clear --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24673 --class=paladin --weather=clear --bot=wait:99999
## Pictures: OUT/<host | client>_names_<said | list>.png
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _who: String = "host"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "client"
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(240)
	while not _main.hud.quiet():  # what is said to who has just come in
		await physics_frame
	if _who == "client":
		await _wait(9)
	_main.vow.done_first(&"first_leader" if _who == "host" else &"first_ambush")
	for i: int in 600:
		await physics_frame
		if not _main.hud._note_texts.is_empty():
			break
	await _shot("said", 30, str(_main.hud._note_texts))
	_main.pause_menu.open()
	await _shot("list", 20, _main.pause_menu._room.text.replace("\n", " / "))
	_main.pause_menu.close()
	await _wait(120)
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String, after: int, said: String) -> void:
	await _wait(after)
	print("NAMES %s %s: %s" % [_who, what, said])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_names_%s.png" % [_out, _who, what])
