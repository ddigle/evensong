extends SceneTree
## Films the drink key in a session (● R124), on the host's screen (a paladin) and on a guest's (an archer) at the same time. For list.txt, two lines that
## start together. Both have their healing potions past the hotbar, and their weapon at hand.
##   guest   the guest drinks: the bottle in his hand on both screens, his bow again after it
##   healed  his HP is up on both, his slot counts one less
##   host    the host drinks
##   gone    his potions went elsewhere as he pressed: he is told there is none, and does not drink on
## Pictures: OUT/<host | guest>_<name>.png, each at the same tick of the day on both.
const HEAL: StringName = &"potion_healing"
const FROM: int = 6000
const TIMES: Dictionary[String, int] = {"guest": FROM + 300, "healed": FROM + 360, "host": FROM + 500, "gone": FROM + 700}
## How long before its picture a key is pressed: the bottle is at his mouth, and the word of it has gone to the other screen and back.
const BEFORE: int = 24
const AT: int = 12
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
	_who = "host" if _main.net.is_host() else "guest"
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(120)
	_main.player.test_aim = Vector2(0, 60) if _who == "guest" else Vector2(40, 40)
	if _who == "host":
		_main.day_clock.set_ticks(FROM)
		_main.net.host._phase_sent = -1
		var lit: Vector2 = _main.world.data.altar_center_px() + Vector2(0, 72)
		for slot: int in _main.net.slots():
			var m: NetMember = _main.net.members[slot]
			m.player.teleport(lit + Vector2(40 if m == _main.net.local else -8, 0))
			m.player.inventory.slots[AT] = ItemStack.new(HEAL, 3, ItemDB.Grade.COMMON)
			m.player.vitals.hp = 50
			m.inventory_dirty = true
	while _main.day_clock.ticks < FROM or _main.day_clock.ticks > FROM + 150:
		await physics_frame
	await _press("guest", "guest")
	await _shot("guest")
	await _shot("healed")
	await _press("host", "host")
	await _shot("host")
	if _who == "host":
		await _till(TIMES["gone"] - BEFORE)
		var bag: Inventory = _guest().player.inventory
		bag.slots[AT + 1] = bag.slots[AT]  # (the guest's screen has it a little later: that is when he presses)
		bag.slots[AT] = null
	await _press("guest", "gone")
	await _shot("gone")
	print("FILM %s done bad=%d" % [_who, _main.net.bad_messages])
	await _wait(60)
	quit()


func _guest() -> NetMember:
	for slot: int in _main.net.slots():
		if (_main.net.members[slot] as NetMember).player.class_id() == "archer":
			return _main.net.members[slot]
	return null


## `who` presses the key a little before the picture `what`.
func _press(who: String, what: String) -> void:
	await _till(TIMES[what] - BEFORE)
	if who == _who:
		Input.action_press(&"drink_heal")
		await _wait(3)
		Input.action_release(&"drink_heal")


func _till(ticks: int) -> void:
	while _main.day_clock.ticks < ticks:
		await physics_frame


func _shot(what: String) -> void:
	await _till(TIMES[what])
	var seen: PackedStringArray = []
	for slot: int in _main.net.slots():
		var p: Player = (_main.net.members[slot] as NetMember).player
		seen.append("%s hp=%d action=%d hand=%s" % [p.class_id(), p.vitals.hp, p.action_anim, p.heard_item() if p.action_anim >= 0 else p.held_id()])
	print("FILM %s_%s: tick=%d left=%d %s said='%s' notes=%s" % [_who, what, _main.day_clock.ticks, Potions.heal_count(_main.player.inventory), seen,
		_main.hud.refused_now(), _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _who, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
