extends SceneTree
## A skill whose cooldown ends: its slot's gold frame (Hud._flash_until), the slots one after another. For list.txt.
## Pictures: OUT/ready_<slot>.png 6 ticks after, ready_over.png; words: the cooldowns then.


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	var p: Player = (current_scene as Main).player
	Main.ready_kit(p)
	for i: int in 30 if blind else 200:
		await physics_frame
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
	p.skills.resource = 100
	for slot: int in SkillState.SLOT_COUNT:
		p.skills.start_cooldown(slot, 40 + 40 * slot)
	for slot: int in SkillState.SLOT_COUNT:
		while p.skills.cooldown(slot) > 0:
			await physics_frame
		for t: int in 6:
			await physics_frame
		await _shot("ready_%d" % slot)
		print("READY slot %d: cooldowns %s" % [slot, range(SkillState.SLOT_COUNT).map(func(k: int) -> int: return p.skills.cooldown(k))])
	for t: int in 60:
		await physics_frame
	await _shot("ready_over")
	quit()


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])
