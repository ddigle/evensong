extends SceneTree
## Films torches thrown in a session (items/torch_throw.gd), on the host's screen and on a guest's at once, by night above ground far from every light. The two
## lines start together:
##   script|film.gd|--host=24691 --net-start=1 --class=paladin --test-no-spawns --test-no-creatures --weather=clear --time=night
##   script|film2.gd|--join=127.0.0.1:24691 --class=archer --weather=clear
## First the guest throws, then the host. Pictures: OUT/<host | guest>_<friend_holds | friend_air_a | friend_air_b | friend_there | my_air_a | my_air_b |
## my_there>.png: the light of a torch in the friend's hand, the friend's on its way (4 and 12 ticks after it is first seen) and down, and the same of one's own.
const THROW_TO: Vector2i = Vector2i(5, 0)

var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"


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
	_main.hud.hover_point = Hud.NOWHERE
	_who = "host" if _main.net.is_host() else "guest"
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(240)
	var altar: Vector2 = _main.world.data.altar_center_px()
	if _who == "host":
		var at: Vector2i = _dark(_main.world.data)
		for slot: int in _main.net.slots():
			var m: NetMember = _main.net.members[slot]
			m.player.teleport(_feet(at if m == _main.net.local else at + Vector2i(0, 3)))
		_main.camera.follow()
	while _main.player.sim_position.distance_to(altar) < 12.0 * Config.TILE:
		await physics_frame
	await _wait(150)
	for turn: String in ["guest", "host"] as Array[String]:
		if turn == _who:
			await _throw()
		else:
			await _watch()
		await _wait(120)
	quit()


func _throw() -> void:
	var p: Player = _main.player
	_hold(TorchThrow.TORCH)
	await _wait(180)
	var to: Vector2i = Aim.feet_cell(p.sim_position) + THROW_TO
	p.test_aim = TorchThrow.middle(to) - p.sim_position
	_shift(true)
	await _wait(6)
	Input.action_press(&"use_item")
	await _wait(3)
	Input.action_release(&"use_item")
	_shift(false)
	await _flight("my", to)
	_hold(&"sword" if p.inventory.count_of(&"sword") > 0 else &"bow")


func _watch() -> void:
	var friend: Player = null
	for slot: int in _main.net.slots():
		if _main.net.members[slot] != _main.net.local:
			friend = _main.net.members[slot].player
	for i: int in 1200:
		if friend.torch_glow >= 1.0:
			break
		await physics_frame
	await _wait(40)
	print("FILM %s: friend's glow=%.2f lit=%s" % [_who, friend.torch_glow, friend.body_light.enabled])
	await _shot("friend_holds")
	await _flight("friend", Aim.feet_cell(friend.sim_position) + THROW_TO)


func _flight(whose: String, to: Vector2i) -> void:
	var waited: int = 0
	while _main.torches_shown.is_empty() and waited < 1200:
		await physics_frame
		waited += 1
	var seen: bool = not _main.torches_shown.is_empty()
	await _wait(4)
	await _shot(whose + "_air_a")
	await _wait(8)
	await _shot(whose + "_air_b")
	var ticks: int = 12
	while not _main.torches_shown.is_empty():
		await physics_frame
		ticks += 1
	await _shot(whose + "_there")
	print("FILM %s: %s torch seen=%s for %d ticks, stands=%s" % [_who, whose, seen, ticks,
		_main.world.data.get_value(WorldData.Layer.PLACEABLE, to) == WorldData.PLACEABLE_TORCH])


func _hold(id: StringName) -> void:
	var inv: Inventory = _main.player.inventory
	for slot: int in inv.hotbar_size:
		if inv.stack_at(slot) != null and inv.stack_at(slot).id == id:
			_main._select_slot(slot)
			return


static func _shift(down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = KEY_SHIFT
	e.physical_keycode = KEY_SHIFT
	e.pressed = down
	Input.parse_input_event(e)


static func _feet(c: Vector2i) -> Vector2:
	return Vector2(c.x * Config.TILE + 8, c.y * Config.TILE + 14)


## The open spot farthest from the altar where both have room to throw.
func _dark(d: WorldData) -> Vector2i:
	var altar: Vector2i = Vector2i(d.altar_center_px()) / Config.TILE
	var best: float = 0.0
	var out: Vector2i = altar
	for y: int in range(16, d.size.y - 16):
		for x: int in range(16, d.size.x - 16):
			var c: Vector2i = Vector2i(x, y)
			if Vector2(c - altar).length() > best and _open(d, c):
				best = Vector2(c - altar).length()
				out = c
	return out


func _open(d: WorldData, c: Vector2i) -> bool:
	for y: int in range(-2, 6):
		for x: int in range(-2, 7):
			if not Movement.can_stand(d, _feet(c + Vector2i(x, y))) or not WorldItems.tile_refusal(d, c + Vector2i(x, y), false).is_empty():
				return false
	return true


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(named: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _who, named])
