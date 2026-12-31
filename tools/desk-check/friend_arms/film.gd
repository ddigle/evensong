extends SceneTree
## A miner (the host) with a torch in his slot shakes the ground, on a guest's screen: it is his pickaxe that comes down. For list.txt, two lines that start
## together. Pictures: OUT/<host | guest>_<up | down>.png, each at the same tick of the day on both.
const FROM: int = 6000
const TIMES: Dictionary[String, int] = {"up": FROM + 300, "down": FROM + 460}
const BEFORE: Dictionary[String, int] = {"up": 16, "down": 32}  # his key, before the picture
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
		var bag: Inventory = _main.player.inventory
		for i: int in bag.hotbar_size:
			if bag.stack_at(i) != null and bag.stack_at(i).id == &"torch":
				bag.select(i)
	while _main.day_clock.ticks < FROM or _main.day_clock.ticks > FROM + 150:
		await physics_frame
	var bad: int = 0
	for what: String in TIMES:
		await _till(TIMES[what] - BEFORE[what])
		if _who == "host":
			_main.player.skills.cooldowns.fill(0)
			Input.action_press(&"skill_1")
			await _wait(3)
			Input.action_release(&"skill_1")
		await _till(TIMES[what])
		var him: Player = _miner()
		var right: bool = him.action_anim == RigData.Anim.PICKAXE and him.wielded_id() == &"pickaxe" and him.held_id() == &"torch"
		bad += int(not right)
		print("ARMS %s %s: action %d at %d, in his slot %s, in his hands %s%s" % [_who, what, him.action_anim, him.action_tick, him.held_id(), him.wielded_id(), "" if right else " BAD"])
		if not blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, _who, what])
	print("ARMS %s done bad=%d" % [_who, bad + _main.net.bad_messages])
	await _wait(60)
	quit()


func _miner() -> Player:
	for slot: int in _main.net.slots():
		if (_main.net.members[slot] as NetMember).player.class_id() == "miner":
			return (_main.net.members[slot] as NetMember).player
	return null


func _till(ticks: int) -> void:
	while _main.day_clock.ticks < ticks:
		await physics_frame


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
