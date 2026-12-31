extends SceneTree
## The skill row and the bars of the turned look (--look=ma, SkillRow), a class to a line of list.txt: nothing gathered, too little for R, enough, full; a skill
## cooling with effects on and no breath; the open bag; long key names. OUT/<class>_<what>.png
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	p.local_input = false
	var its: String = p.class_id()
	for id: StringName in [&"wood", &"stone", &"torch", &"iron_ore"] as Array[StringName]:
		p.inventory.add(id, 12)
	p.inventory.add(Hud.HEAL_ITEM, 3, ItemDB.Grade.FINE)
	await _wait(240)
	print("EVENSONG_FILM %s apart %s seen %s" % [its, SkillRow.on(), root.get_visible_rect().size])
	var herbs: StringName = Config.HERBALIST_MATERIAL_ITEM
	var cost: int = Skills.signature_cost(its)
	var cap: int = Skills.resource_cap(its)
	var steps: Dictionary[String, int] = {"none": 0, "short": cost - 1 if cap <= 0 else cost / 2, "enough": cost + (1 if cap <= 0 else 10), "full": cap if cap > 0 else 12}
	for what: String in steps:
		if cap > 0:
			p.skills.resource = steps[what]
		else:
			for i: int in p.inventory.size():
				if p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == herbs:
					p.inventory.remove(i, p.inventory.stack_at(i).count)
			if steps[what] > 0:
				p.inventory.add(herbs, steps[what])
		await _wait(6 if what == "enough" else 60)
		await _shot("%s_%s" % [its, what])
	p.skills.start_cooldown(1, Skills.cooldown_ticks(Skills.slot_skill(p, 1)))
	p.vitals.buff_ticks = 600
	p.vitals.poison_ticks = 300
	p.vitals.stamina = 5
	await _wait(8)
	await _shot("%s_cooling" % its)
	_main.hud.toggle_open()
	await _wait(20)
	await _shot("%s_bag" % its)
	_main.hud.toggle_open()
	var names: GameSettings = GameSettings.new()
	for row: Array in [[&"skill_1", KEY_SPACE], [&"skill_2", KEY_SHIFT], [&"skill_signature", KEY_CTRL], [&"drink_heal", KEY_ALT]]:
		var action: StringName = row[0]
		var code: Key = row[1]
		var key: InputEventKey = InputEventKey.new()
		key.physical_keycode = code
		names.bind(action, key)
	names.apply()
	_main.hud._redraw_soon()
	await _wait(20)
	await _shot("%s_names" % its)
	if its == "paladin":
		for gone: float in [0.1, 0.72, 0.95, 1.2, 1.9] as Array[float]:
			_main.day_clock.set_ticks(roundi(gone * Config.DAY_TICKS) if gone < 1.0 else Config.DAY_TICKS + roundi((gone - 1.0) * Config.NIGHT_TICKS))
			await _wait(60)
			await _shot("hour_%d" % roundi(gone * 100))
	print("EVENSONG_FILM done")
	quit()


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
