extends "stops.gd"
## What is seen as a swing knocks a crossbow's bolt out of the air (Swat). For swat.txt; OUT/stuck_<map>_<what>.png:
##   swat_<right | left | up | down>: seven moments of him in a row, 3 ticks apart, the third the one it is struck in: the bolt comes from there
##   swat_all: the whole picture at the fifth of them, from the right
##   swat_hit: the same seven of a bolt nobody struck, which hits him: the two should not be taken for each other
const FROM: Dictionary[String, Vector2] = {"right": Vector2.RIGHT, "left": Vector2.LEFT, "up": Vector2.UP, "down": Vector2.DOWN, "hit": Vector2.RIGHT}
const FAR: float = 72.0


func _course(_f: BossFight) -> void:
	var a: Arena = _main.arena_here()
	var p: Player = _main.player
	p.teleport(_open(_main.current_world().data, p.sim_position))
	await _wait(500)
	p.local_input = true  # a swing goes on only so
	for what: String in FROM:
		var from: Vector2 = FROM[what]
		var foe: HereticSim = a.spawn_heretic(p.sim_position + from * FAR, HereticSim.CROSSBOW)
		foe.stun_ticks = 900
		p.vitals.hp = Config.PLAYER_HP_MAX
		await _wait(30)
		a._shoot_bolt(foe, -from)
		var b: BossFight.Bolt = a.bolts[-1]
		var lands: int = floori((FAR - 16.0) / b.speed * 60.0)
		var mouse: Vector2 = p.sim_position + Combat.lifted(Config.SHOT_DRAW_LIFT_PX) + from * 40.0
		var pressed: int = lands - Combat.impact_tick(&"sword")
		p.test_aim = mouse - p.sim_position
		for t: int in lands - STEP * 2:
			if what != "hit":
				if t == pressed:
					Input.action_press(&"use_item")
				elif t == pressed + 2:
					Input.action_release(&"use_item")
			await physics_frame
		var rows: Dictionary[String, Image] = {}
		for i: int in MOMENTS:
			var whole: Image = await _look()
			if i == 4 and what == "right" and whole != null:
				whole.save_png("%s/stuck_%s_swat_all.png" % [OS.get_environment("OUT"), _tag])
			_put(rows, what, whole, p.sim_position, i)
			await _wait(STEP)
		_say("%s: stopped by %s, %d hp" % [what, b.stopped_by, p.vitals.hp])
		if rows.has(what):
			rows[what].save_png("%s/stuck_%s_swat_%s.png" % [OS.get_environment("OUT"), _tag, what])
		Input.action_release(&"use_item")
		a.heretics.clear()
		await _wait(90)
