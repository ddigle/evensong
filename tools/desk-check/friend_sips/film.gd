extends SceneTree
## A cleric (the host) drinks a potion with its key, then casts, on a guest's screen: the first is seen as a drink, the second as a spell; both use one
## action. For list.txt, two lines that start together. Pictures: OUT/<host | guest>_<drink | spell>.png, each at the same tick of the day on both.
const FROM: int = 6000
const TIMES: Dictionary[String, int] = {"drink": FROM + 300, "spell": FROM + 460}
const KEYS: Dictionary[String, StringName] = {"drink": &"drink_heal", "spell": &"skill_1"}
const BEFORE: int = 22  # his key, before the picture: the act is well begun on the other screen
var _main: Main
var _who: String = "host"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "guest"
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(120)
	_main.player.test_aim = Vector2(0, 60)
	if _who == "host":
		_main.day_clock.set_ticks(FROM)
		_main.net.host._phase_sent = -1
		var lit: Vector2 = _main.world.data.altar_center_px() + Vector2(0, 72)
		for slot: int in _main.net.slots():
			var m: NetMember = _main.net.members[slot]
			m.player.teleport(lit + Vector2(0 if m == _main.net.local else 44, 0))
			m.player.inventory.slots[12] = ItemStack.new(&"potion_healing", 3, ItemDB.Grade.COMMON)
			m.player.vitals.hp = 50
			m.inventory_dirty = true
	while _main.day_clock.ticks < FROM or _main.day_clock.ticks > FROM + 150:
		await physics_frame
	var bad: int = 0
	for what: String in TIMES:
		await _till(TIMES[what] - BEFORE)
		if _who == "host":
			Input.action_press(KEYS[what])
			await _wait(3)
			Input.action_release(KEYS[what])
		await _till(TIMES[what])
		var him: Player = _cleric()
		var right: bool = him.action_anim == Config.DRINK_ANIM and him.sips() == (what == "drink")
		bad += int(not right)
		print("SIPS %s %s: action %d at %d, held %s, drinks %s%s" % [_who, what, him.action_anim, him.action_tick, him.seen_id(), him.sips(), "" if right else " BAD"])
		if not blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, _who, what])
	print("SIPS %s done bad=%d" % [_who, bad + _main.net.bad_messages])
	await _wait(60)
	quit()


func _cleric() -> Player:
	for slot: int in _main.net.slots():
		if (_main.net.members[slot] as NetMember).player.class_id() == "cleric":
			return (_main.net.members[slot] as NetMember).player
	return null


func _till(ticks: int) -> void:
	while _main.day_clock.ticks < ticks:
		await physics_frame


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
