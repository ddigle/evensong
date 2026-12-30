extends SceneTree
## A boss's room with what the screen tells the player on at once: his own little HP (LowHp), two friends with little (CombatView.friend_beat), Space without
## the stamina (Hud), the slots whose cooldown is over: which is read first, and does one hide another or the boss's warning? For list.txt.
## Pictures: OUT/<leader | saint>_<none | all | r | back>_<0..2>.png: nothing on; all of it; the gold frame of R alone; the fainter one of 1 and 2 alone;
## each at three moments of the boss's attack. Words: what is on.

const HP: Array[int] = [60, 28, 8]


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or (current_scene as Main).allies.is_empty() or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	var me: Player = main.player
	Main.ready_kit(me)
	me.inventory.select(Main.weapon_slot(me.inventory, me.class_id()))
	var who: String = "saint" if main.arena_here().boss.saint() else "leader"
	for t: int in 30 if blind else 200:
		_keep(main, false)
		await physics_frame
	for what: String in ["none", "all", "r", "back"]:
		for k: int in 3:
			for t: int in 37:
				_keep(main, what == "all")
				await physics_frame
			if what == "all":
				me.dash_refused.emit()
			for slot: int in SkillState.SLOT_COUNT:
				var lit: bool = what == "all" or what == ("r" if slot == Skills.Slot.SIGNATURE else "back")
				main.hud._flash_until[slot] = Time.get_ticks_msec() + 5000 if lit and not Skills.slot_skill(me, slot).is_empty() else 0
			for t: int in 5:
				_keep(main, what == "all")
				await physics_frame
			for i: int in 3:  # the long frame after a picture runs those five at once
				await process_frame
			main.hud.low_hp.set_process(false)
			main.hud.low_hp.modulate.a = LowHp.strength(me.vitals.hp, 0)
			await _shot("%s_%s_%d" % [who, what, k])
			main.hud.low_hp.set_process(true)
			print("ORDER %s %s %d: edges %s, line '%s', slots %s, friends %s" % [who, what, k, main.hud.low_hp.visible, main.hud._skill_text, main.hud._flash_until.map(
				func(ms: int) -> bool: return ms > Time.get_ticks_msec()), main.allies.map(func(p: Player) -> int: return p.vitals.hp)])
	quit()


## Nobody is hurt; with `low` they are as the cues want them.
static func _keep(main: Main, low: bool) -> void:
	main.player.vitals.invuln_ticks = 2
	main.player.vitals.hp = 10 if low else Config.PLAYER_HP_MAX
	main.player.vitals.stamina = 5 if low else Config.STAMINA_MAX
	main.player.skills.resource = 100
	for i: int in main.allies.size():
		main.allies[i].vitals.invuln_ticks = 2
		main.allies[i].vitals.hp = HP[i] if low else Config.PLAYER_HP_MAX


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])
