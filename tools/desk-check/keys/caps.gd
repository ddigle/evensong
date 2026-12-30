extends SceneTree
## The skill row's keys: as they are, while the second waits for the swing playing to be over, while the skills cool, with keys the player changed (on small caps, above the slots) and with a gamepad. Pictures: OUT/<class>_<what>.png


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	var m: Main = current_scene
	var p: Player = m.player
	Main.ready_kit(p)
	await _wait(150)
	await _shot(m, "as_it_is")
	await _waiting(m, p)
	for slot: int in 2:
		p.skills.cooldowns[slot] = 200 + 150 * slot
	await _shot(m, "cooling")
	var its: GameSettings = GameSettings.new()
	for row: Array in [[&"skill_1", KEY_TAB], [&"skill_2", KEY_BRACKETLEFT], [&"skill_3", KEY_Q], [&"skill_signature", KEY_PAGEUP]]:
		_bind(its, StringName(str(row[0])), int(str(row[1])))
	its.apply()
	await _shot(m, "narrow")
	for row: Array in [[&"skill_1", KEY_KP_1], [&"skill_2", KEY_SPACE], [&"skill_3", KEY_SHIFT], [&"skill_signature", KEY_E]]:
		_bind(its, StringName(str(row[0])), int(str(row[1])))
	its.apply()
	await _shot(m, "wide")
	GameSettings.new().apply()
	Pad.on = true
	await _shot(m, "pad")
	quit()


## The second skill's key a few ticks into a swing: its slot is framed till the skill goes (Player.waiting_skill).
func _waiting(m: Main, p: Player) -> void:
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
	p.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 20)
	SkillAim.on = false
	p.skills.resource = 100
	p.test_aim = Vector2(24, 0)
	Input.action_press(&"use_item")
	while p.action_anim < 0 or p.action_tick < 4 or p.action_tick > 6:
		await physics_frame
	Input.action_press(&"skill_2")
	for i: int in 20:
		if p.waiting_skill() >= 0:
			break
		await physics_frame
	print("WAITING %s %d" % [p.class_id(), p.waiting_skill()])
	await _shot(m, "waiting")
	Input.action_release(&"skill_2")
	Input.action_release(&"use_item")
	await _wait(90)
	p.test_aim = null


func _bind(its: GameSettings, action: StringName, code: int) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = code as Key
	its.bind(action, key)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(m: Main, what: String) -> void:
	m.hud.canvas.queue_redraw()
	await _wait(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), m.player.class_id(), what])
