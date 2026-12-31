extends "film.gd"
## The same with his skills (1, 2, 3 and R), from the north edge of the wheat, the mouse on the scarecrow: a number for each blow of theirs that comes there,
## and none for what strikes nobody. A class a line in list.txt.
## Pictures: OUT/skill_<class>_<skill>_<a | b | c>.png: as the first number is there, 6 and 40 ticks later (three tolls of the bell are 60 apart).
const KEYS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3", &"skill_signature"]


func _film(north: Vector2) -> void:
	var p: Player = _main.player
	p.inventory.slots[p.inventory.selected] = ItemStack.new(StringName(Combat.class_weapon(p.class_id()) + "_t1"), 1, 0)
	p.inventory.changed.emit()
	for slot: int in KEYS.size():
		var id: StringName = Skills.slot_skill(p, slot)
		p.teleport(north)
		p.vitals.stamina = Config.STAMINA_MAX
		p.skills.cooldowns.fill(0)
		p.skills.resource = Skills.resource_cap(p.class_id())
		p.test_aim = _on_it(north) if id in [Skills.PIERCING_ARROW, Skills.FAN_SHOT] else Vector2(0, 30)
		_main.camera.follow()
		await _wait(100)
		Feel._live.played.clear()
		Input.action_press(KEYS[slot])
		await _wait(4)
		Input.action_release(KEYS[slot])
		var waited: int = 0
		while Feel._live.played.get(&"straw", 0) == 0 and waited < 240:
			await _wait(1)
			waited += 1
		await _shot("%s_%s_a" % [p.class_id(), id])
		await _wait(6)
		await _shot("%s_%s_b" % [p.class_id(), id])
		await _wait(34)
		await _shot("%s_%s_c" % [p.class_id(), id])
		await _wait(120)
		print("FILM %s %s told=%d, the first after %d ticks, one is %d" % [p.class_id(), id, Feel._live.played.get(&"straw", 0), waited + 4, Straw.skill_worth(p, id)])


func _shot(named: String) -> void:
	await super("skill_" + named)
