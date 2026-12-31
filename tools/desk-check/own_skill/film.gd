extends SceneTree
## A guest archer calls the arrow rain, on his own screen: from the press on the bow is in his hand and the place it comes down on is shown, as in a game alone.
## For list.txt, two lines that start together. Pictures of the guest's: OUT/guest_<press | loose | rain>.png, so many ticks after his key.
const AT: Dictionary[String, int] = {"press": 8, "loose": 16, "rain": 34}
const FROM: int = 6000
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(120)
	if _main.net.is_host():
		_main.day_clock.set_ticks(FROM)
		_main.net.host._phase_sent = -1
		for slot: int in _main.net.slots():
			var m: NetMember = _main.net.members[slot]
			m.player.teleport(_main.world.data.altar_center_px() + Vector2(0 if m == _main.net.local else 44, 72))
			m.player.skills.resource = 100
		await _wait(600)
		quit()
		return
	var me: Player = _main.player
	me.test_aim = Vector2(70, 60)
	while _main.day_clock.ticks < FROM or me.skills.resource < Skills.signature_cost("archer"):
		await physics_frame
	await _wait(120)
	Input.action_press(&"skill_signature")
	var bad: int = 0
	var t: int = 0
	for what: String in AT:
		while t < AT[what]:
			await physics_frame
			t += 1
			if t == 3:
				Input.action_release(&"skill_signature")
		var cast: bool = me.action_skill == Skills.ARROW_RAIN and Gear.base(me.wielded_id()) == &"bow"
		bad += int(what != "rain" and not cast)
		print("OWN %s: %s at %d, in his hand %s, for %s" % [what, me.action_skill, me.action_tick, me.wielded_id(), me.action_target])
		if not blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/guest_%s.png" % [out, what])
	print("OWN done bad=%d" % (bad + _main.net.bad_messages))
	await _wait(60)
	quit()


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
