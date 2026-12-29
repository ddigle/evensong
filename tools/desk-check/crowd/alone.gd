extends SceneTree
## Films each class's signature (R) and both its choice skills (3) by themselves, by day in the village and in the dungeon's dark: the pictures of before and after
## a change to what the skills' light is made of (view3d/casts, CastFx.lamp) are put side by side. The lines are in alone.txt, one for each class and place:
##   script|alone.gd|--class=paladin --test-choice --test-no-spawns --test-no-creatures --weather=clear --map=new --time=day
##   script|alone.gd|--class=paladin --test-choice --test-no-spawns --test-no-creatures --map=new --test-room=ambush
## Pictures: OUT/alone_<class>_<day|dark>_<skill>_<ticks since the key>.png; what goes wrong is in OUT/alone_<class>_<day|dark>.txt.

const SHOTS: PackedInt32Array = [30, 50, 75, 110]

var _main: Main
var _log: FileAccess


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	var p: Player = _main.player
	var place: String = "dark" if CliOptions.current().test_room else "day"
	if not OS.get_environment("OUT").is_empty():
		_log = FileAccess.open("%s/alone_%s_%s.txt" % [OS.get_environment("OUT"), p.class_id(), place], FileAccess.WRITE)
	Main.ready_kit(p)
	p.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 20)
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
	p.test_aim = Vector2(36, 0)
	SkillAim.on = false
	for i: int in 200:
		await process_frame
	var a: Arena = _main.arenas[_main.current_map]
	a.heretics.clear()
	for id: StringName in [Skills.slot_skill(p, Skills.Slot.SIGNATURE)] + Skills.choices(p.class_id()):
		var own: bool = id != Skills.slot_skill(p, Skills.Slot.SIGNATURE)
		p.skills.choice = id if own else p.skills.choice
		p.skills.resource = 100
		for slot: int in 4:
			p.skills.start_cooldown(slot, 0)
		p.vitals.hp = 60
		var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(36, 0), HereticSim.KNIFE)
		a.casts.note(p.get_instance_id(), h)
		var key: StringName = &"skill_3" if own else &"skill_signature"
		Input.action_press(key)
		var from: int = Engine.get_physics_frames()
		for age: int in SHOTS[-1] + 1:
			while Engine.get_physics_frames() < from + age:
				await physics_frame
			p.vitals.invuln_ticks = 2
			h.hp = h.max_hp()
			h.cooldown = 60
			if age == 3:
				Input.action_release(key)
			if SHOTS.has(age):
				if View3D.live != null:
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("%s/alone_%s_%s_%s_%03d.png" % [OS.get_environment("OUT"), p.class_id(), place, id, age])
				_say("ALONE %s %s %s %d casts=%d strikes=%d zones=%d went=%s" % [p.class_id(), place, id, age, a.casts.list.size(), a.strikes.size(), a.zones.size(),
					p.skills.cooldown(Skills.Slot.CHOICE if own else Skills.Slot.SIGNATURE) > 0])
		a.heretics.clear()
		for i: int in 200:  # all of it is over
			await physics_frame
	quit()


func _say(line: String) -> void:
	print(line)
	if _log != null:
		_log.store_line(line)
		_log.flush()
