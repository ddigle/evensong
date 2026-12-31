extends SceneTree
## Where the time goes from the press in the start menu to a new world's picture (Opening), and what going down at once costs. For list.txt; the four
## start together and wait their turn:
##   script|parts.gd|--title --map=new --look=ma
##   script|parts_again.gd|--title --map=new --look=ma
##   script|down_soon.gd|--title --map=new --look=ma
##   script|down_later.gd|--title --map=new --look=ma
## The first one finds the files and the shaders cold. Printed: PART lines, one for each place passed ("<ms since the one before> <ms since the press>
## <what>"), then the frames till the picture. down_*: a DOWN line, travel() itself, the rest of its frame and the five frames after; soon: as the world stands, the
## dungeon's flat picture is not made yet; later: LATER seconds on, it is.

const TURN: float = 24.0
const IN_MENU: float = 5.0
const LATER: float = 6.0

var turn: int = 0
var which: String = "cold"
## Seconds in the world before he goes down; less than none: he does not.
var down_in: float = -1.0


func _initialize() -> void:
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"
	if not blind:
		await _wait(turn * TURN)
	await process_frame  # the flags are read (Cli)
	change_scene_to_file("res://scenes/title.tscn")
	await _wait(0.2 if blind else IN_MENU)
	var menu: TitleMenu = current_scene as TitleMenu
	menu.picked_character = "재는 이"
	menu.new_class = "paladin"
	Opening.begin()
	menu.pick_world("재는 땅", 8)
	var frames: PackedStringArray = []
	var main: Main = null
	while true:
		var t: int = Time.get_ticks_usec()
		await process_frame
		main = current_scene as Main
		if main == null or main.player == null:
			continue
		if frames.is_empty():
			Opening.at("the world stands")
		frames.append("%.0f" % ((Time.get_ticks_usec() - t) / 1000.0))
		if down_in >= 0.0 and (blind or View3D.live != null) or blind or View3D.live != null and not View3D.live._curtain.visible:
			break
	Opening.at("the picture")
	for line: String in Opening.told():
		print("PART %s %s" % [which, line])
	print("PART %s frames from the one it stands in: %s ms" % [which, " ".join(frames)])
	if down_in >= 0.0:
		await _down(main)
	quit()


func _down(main: Main) -> void:
	await _wait(down_in)
	var cave: CaveView = main.worlds[Config.MAP_DUNGEON].cave
	var whole: bool = cave.stage == CaveView.Stage.DONE
	var last: int = Time.get_ticks_usec()
	var went: bool = main.travel(Config.MAP_DUNGEON)
	var ms: PackedStringArray = ["%.0f" % ((Time.get_ticks_usec() - last) / 1000.0)]
	last = Time.get_ticks_usec()
	for i: int in 6:
		await process_frame
		ms.append("%.0f" % ((Time.get_ticks_usec() - last) / 1000.0))
		last = Time.get_ticks_usec()
	print("DOWN %s: went %s, its flat picture was made before: %s; travel() and the frames after: %s ms" % [which, went, whole, " ".join(ms)])


func _wait(sec: float) -> void:
	var till: int = Time.get_ticks_msec() + roundi(sec * 1000.0)
	while Time.get_ticks_msec() < till:
		await process_frame
