extends "table.gd"
## For a window: what leaves the hand for a skill whose place the rules have at once (Sent): the archer's two that come down out of the sky, the herbalist's that
## are thrown (sent.txt). Three ways, 80 px off. Pictures: OUT/sent_<class>_<skill>_<way>_<ticks after the skill lands>.png. Without a window the course is run, and told where each begins.
const SKILLS: Dictionary[String, Array] = {"archer": [&"arrow_rain", &"star_rain"], "herbalist": [&"healing_mist", &"night_forest", &"moon_caps"]}
const AT: Array[int] = [0, 2, 5, 9, 12, 15, 22, 31]
const WAYS: Dictionary[int, String] = {0: "right", 3: "down_left", 6: "up"}


func _go_on() -> void:
	var p: Player = _main.player
	var a: Arena = _main.arenas[Config.MAP_SURFACE]
	p.inventory.slots[2] = ItemStack.new(Config.HERBALIST_MATERIAL_ITEM, 99, 0)
	for id: StringName in SKILLS.get(p.class_id(), []):
		var slot: int = Skills.Slot.CHOICE if Skills.is_choice(id) else Skills.Slot.SIGNATURE
		p.skills.choice = id if slot == Skills.Slot.CHOICE else p.skills.choice
		for way: int in WAYS:
			p.teleport(_at)
			p.skills.cooldowns.fill(0)
			p.skills.resource = Skills.resource_cap(p.class_id())
			var h: HereticSim = a.spawn_heretic(_at + _way(way) * 80.0, HereticSim.KNIFE)
			h.stun_ticks = 900
			a.casts.note(p.get_instance_id(), h)
			await _wait(20)
			var land: int = Skills.impact_tick(id)
			for t: int in land + AT[-1] + 1:
				p.tick_controls(Vector2i.ZERO, _at + _way(way) * 80.0, true, false, false, 1.0 / 60.0, false, false, t == 0, slot if t == 0 else -1)
				await _tick()
				if t == land:
					print("SENT %s %s %s: cast %s, from %s" % [p.class_id(), id, WAYS[way], not a.strikes.is_empty() or not a.zones.is_empty() or not a.casts.list.is_empty(),
						Sent.leaves(p.get_instance_id(), p.class_id() == "herbalist") - Vector3(_at.x, _at.y, 0.0)])
				if t - land in AT:
					await _shot("%s_%s_%d" % [id, WAYS[way], t - land])
			a.heretics.clear()
			a.zones.clear()
			await _wait(60)


func _shot(what: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/sent_%s_%s.png" % [OS.get_environment("OUT"), _main.player.class_id(), what])
