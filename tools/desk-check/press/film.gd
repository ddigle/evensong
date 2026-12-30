extends SceneTree
## A skill's key pressed early in a swing waits till that is over (Player.waiting_skill): its slot is framed meanwhile. With the attack held, each of the
## keys 2 and R is pressed 6 ticks into a swing. For list.txt.
## Pictures: OUT/<class>_<2|r>_<before | 4 and 20 ticks after the key | gone, when the skill has begun>.png; words: how many ticks it waited.

const KEYS: Dictionary[StringName, String] = {&"skill_2": "2", &"skill_signature": "r"}
const SHOTS: PackedInt32Array = [4, 20]


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	var p: Player = (current_scene as Main).player
	Main.ready_kit(p)
	p.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 20)
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
	SkillAim.on = false
	for i: int in 30 if blind else 200:
		await physics_frame
	for key: StringName in KEYS:
		var name: String = "%s_%s" % [p.class_id(), KEYS[key]]
		p.skills.resource = 100
		p.skills.cooldowns.fill(0)
		p.test_aim = Vector2(24, 0)
		Input.action_press(&"use_item")
		while p.action_anim < 0 or p.action_tick < 6 or p.action_tick > 8 or not p.action_skill.is_empty():
			await physics_frame
		await _shot("%s_before" % name)
		while p.action_anim < 0 or p.action_tick < 6 or p.action_tick > 8 or not p.action_skill.is_empty():
			await physics_frame  # taking a picture takes longer than a tick
		Input.action_press(key)
		var t: int = 0
		while p.action_skill.is_empty() and t < 90:
			await physics_frame
			t += 1
			if t == 3:
				Input.action_release(key)
			if t in SHOTS:
				await _shot("%s_%d" % [name, t])
		print("KEY %s: %s after %d ticks" % [name, p.action_skill, t])
		await _shot("%s_gone" % name)
		Input.action_release(&"use_item")
		for i: int in 90:
			await physics_frame
	quit()


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])
