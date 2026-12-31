extends SceneTree
## How long a new world takes from the press to the picture, and whether the start menu stutters while it reads. For list.txt, one after the other
## (they start together and wait their turn):
##   script|film.gd|--title --map=new --look=ma
##   script|film_ahead.gd|--title --map=new --look=ma
##   script|film_again.gd|--title --map=new --look=ma
## film.gd and film_again.gd: as it was, the village is asked for when the world stands. film_ahead.gd: the menu has read it. The first of the three also
## finds the files and the shaders cold. Printed: AHEAD lines. Pictures: OUT/ahead_<which>.png, the first frame without the dark.

## Seconds before the first of the three, between them, and in the menu before the press.
const TURN: float = 26.0
const IN_MENU: float = 6.0

var turn: int = 0
var ahead: bool = false
var which: String = "late"


func _initialize() -> void:
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	if DisplayServer.get_name() == "headless" or out.is_empty():
		await _longest(0.5)
		quit()
		return
	await _longest(turn * TURN)
	await process_frame  # the flags are read (Cli)
	var kind: Village.Kind = Village.new_kind
	if not ahead:
		Village.new_kind = Village.Kind.NONE  # the menu does not ask then
	change_scene_to_file("res://scenes/title.tscn")
	await process_frame
	await process_frame
	Village.new_kind = kind
	var began: int = Time.get_ticks_msec()
	var worst: float = 0.0
	var read: int = -1
	while Time.get_ticks_msec() - began < IN_MENU * 1000.0:
		var t: int = Time.get_ticks_usec()
		await process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		if read < 0 and not Town3D._asked.is_empty() and Town3D._has_come():
			read = Time.get_ticks_msec() - began
	print("AHEAD %s menu: the village was read after %d ms (-1: not), the longest frame %.0f ms" % [which, read, worst])
	var menu: TitleMenu = current_scene as TitleMenu
	menu.picked_character = "재는 이"
	menu.new_class = "paladin"
	var press: int = Time.get_ticks_msec()
	menu.pick_world("재는 땅", 8)
	var stands: int = -1
	var lives: int = -1
	while true:
		await process_frame
		var now: int = Time.get_ticks_msec() - press
		var main: Main = current_scene as Main
		if main == null or main.player == null:
			continue
		if stands < 0:
			stands = now
		if View3D.live == null:
			continue
		if lives < 0:
			lives = now
		if not View3D.live._curtain.visible:
			print("AHEAD %s press: the world stands at %d ms, the village is there at %d ms, the picture at %d ms" % [which, stands, lives, now])
			for map: int in main.worlds:
				print("AHEAD %s of it: map %d was made in %.0f ms and laid out flat in %.0f ms" % [which, map, main.worlds[map].generation_ms, main.worlds[map].view_ms])
			break
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/ahead_%s.png" % [out, which])
	print("AHEAD %s after: the longest frame of two seconds %.0f ms" % [which, await _longest(2.0)])
	quit()


## Waits `sec` and says how long the longest frame was (ms).
func _longest(sec: float) -> float:
	var till: int = Time.get_ticks_msec() + roundi(sec * 1000.0)
	var worst: float = 0.0
	while Time.get_ticks_msec() < till:
		var t: int = Time.get_ticks_usec()
		await process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
	return worst
