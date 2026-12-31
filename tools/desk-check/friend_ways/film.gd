extends SceneTree
## Two players' blows and walks the picture's eight ways, on the host's screen (a paladin, his sword) and on a guest's (an archer, his bow) at the same
## time: in each picture either should look the way he strikes, shoots or walks, on his own screen and on the other's. For list.txt, four lines that start
## together: a session as it is played now (now_*), and one with its ground turned (film3.gd: ma_*; --look=ma is for a game alone, so the film asks for it).
## Pictures: OUT/<now | ma>_<host | guest>_<blow | walk>_<right | down_right | down | down_left | left | up_left | up | up_right>.png, each at the same
## tick of the day on both.
const NAMES: PackedStringArray = ["right", "down_right", "down", "down_left", "left", "up_left", "up", "up_right"]
const FIELD: Vector2i = Vector2i(60, 74)
const FROM: int = 6000
## A blow, its picture, a walk, its picture: the ticks each way takes, and how long before a picture its key goes down.
const EACH: int = 150
const BLOW: int = 20
const WALK: int = 26
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"
var _look: String = "now"
var _wrong: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main:
		await process_frame
	MapCam.asked = _look == "ma"  # before the picture is built (View3D._start)
	while (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	if _blind and MapCam.asked:
		MapCam.now = MapCam.of(_main.world.data)
	_who = "host" if _main.net.is_host() else "guest"
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(120)
	var me: Player = _main.player
	if _who == "host":
		_main.day_clock.set_ticks(FROM)
		_main.net.host._phase_sent = -1
		for slot: int in _main.net.slots():
			var m: NetMember = _main.net.members[slot]
			m.player.teleport(Arena.spawn_feet(FIELD) + MapCam.now.on_map(Vector2(-40 if m == _main.net.local else 40, 0)))
			m.player.inventory.slots[0] = ItemStack.new(&"sword" if m == _main.net.local else &"bow", 1, ItemDB.Grade.NONE)
			m.player.inventory.select(0)
			m.inventory_dirty = true
	while _main.day_clock.ticks < FROM or _main.day_clock.ticks > FROM + 200:
		await physics_frame
	for i: int in 8:
		var seen: Vector2i = Aim.SECTOR_OFFSETS[i]
		var at: int = FROM + 260 + EACH * i
		me.test_aim = Vector2(MapCam.now.key(seen)).normalized() * 60.0
		await _till(at - BLOW)
		Input.action_press(&"use_item")
		await _wait(3)
		Input.action_release(&"use_item")
		await _till(at)
		await _shot("blow_" + NAMES[i], seen)
		me.test_aim = null
		await _till(at + 80 - WALK)
		_press(seen, true)
		await _till(at + 80)
		await _shot("walk_" + NAMES[i], seen)
		_press(seen, false)
		_press(-seen, true)  # and back to where he stood
		await _till(at + 80 + WALK)
		_press(-seen, false)
	print("FILM %s_%s done bad=%d wrong=%d" % [_look, _who, _main.net.bad_messages, _wrong])
	await _wait(60)
	quit()


func _press(seen: Vector2i, down: bool) -> void:
	var keys: Dictionary[StringName, bool] = {&"move_right": seen.x > 0, &"move_left": seen.x < 0, &"move_down": seen.y > 0, &"move_up": seen.y < 0}
	for key: StringName in keys:
		if keys[key] and down:
			Input.action_press(key)
		elif keys[key]:
			Input.action_release(key)


func _till(ticks: int) -> void:
	while _main.day_clock.ticks < ticks:
		await physics_frame


func _shot(what: String, way: Vector2i) -> void:
	var seen: PackedStringArray = []
	for slot: int in _main.net.slots():
		var p: Player = (_main.net.members[slot] as NetMember).player
		var looks: Vector2i = Aim.SECTOR_OFFSETS[MapCam.now.side(p.shown.sector)]
		if looks != way or what.begins_with("blow") != (p.action_anim >= 0):
			_wrong += 1
		seen.append("%s action=%d looks %s of %s, drawn %s" % [p.class_id(), p.action_anim, looks, way, RigData.DIR_NAMES[p.character.direction]])
	print("FILM %s_%s_%s: tick=%d %s" % [_look, _who, what, _main.day_clock.ticks, seen])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [_out, _look, _who, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
