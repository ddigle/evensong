extends SceneTree
## Films the choice skills (key 3) in the running game, on foes that stand round their place, and prints how long the frames took. For list.txt:
##   script|film.gd|--class=paladin --test-choice --test-no-spawns --test-no-creatures
## Pictures: OUT/<skill>_<turn>_<ticks since the cast>.png. The turn "first" has a skill's first use in it (its stall, if any), "dark" the light
## that goes down before the blow. The paladin does the miner's skill too: only the figure is another one.

const AGES: PackedInt32Array = [8, 22, 29, 31, 34, 40, 52, 75]
const TURNS: Array[Array] = [[&"judgement", "first"], [&"judgement", "day"], [&"judgement", "dark"], [&"upheaval", "first"], [&"upheaval", "day"],
	[&"judgement", "night"], [&"judgement", "night_dark"], [&"upheaval", "night"]]

var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run: does the key work
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	for i: int in 200:
		await process_frame
	for turn: Array in TURNS:
		var skill: StringName = turn[0]
		var name: String = turn[1]
		await _turn(skill, name)
	quit()


func _turn(skill: StringName, name: String) -> void:
	var p: Player = _main.player
	var a: Arena = _main.arenas[_main.current_map]
	var points: bool = Skills.at_point(skill)
	CliOptions.current().test_choice_dark = name.ends_with("dark")
	_main.day_clock.ticks = Config.DAY_TICKS + Config.NIGHT_TICKS / 2 if name.begins_with("night") else Config.DAY_TICKS / 2
	p.skills.choice = skill
	var to: Vector2 = p.sim_position + Vector2(80 if points else 96, 0)
	p.test_aim = to - p.sim_position
	for off: Vector2 in ([Vector2(-20, -8), Vector2(18, 6), Vector2(2, 20), Vector2(4, -24), Vector2(50, 0)] if points \
			else [Vector2(-62, 2), Vector2(-40, -4), Vector2(-16, 4), Vector2(2, -2), Vector2(-30, 44)]) as Array[Vector2]:
		a.spawn_heretic(to + off, HereticSim.KNIFE).stun_ticks = 90
	for i: int in 30:
		await process_frame
	p.skills.start_cooldown(Skills.Slot.CHOICE, 0)
	Input.action_press(&"skill_3")
	await physics_frame
	await physics_frame
	Input.action_release(&"skill_3")
	await _film(a, "%s_%s" % [skill, name])
	a.heretics.clear()
	p.vitals.hp = Config.PLAYER_HP_MAX
	while not a.casts.list.is_empty():
		await process_frame


func _film(a: Arena, name: String) -> void:
	var left: int = 0
	var last: int = Time.get_ticks_usec()
	var ms: PackedFloat32Array = []
	for i: int in 900:
		await process_frame
		var now: int = Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
		if left < AGES.size() and not a.casts.list.is_empty() and a.casts.list[0].age >= AGES[left]:
			var age: int = a.casts.list[0].age
			if View3D.live != null:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/%s_%02d.png" % [OS.get_environment("OUT"), name, age])
			last = Time.get_ticks_usec()  # the saving is not the game's
			while left < AGES.size() and AGES[left] <= age:
				left += 1
		if left == AGES.size():
			break
	ms.sort()
	if ms.size() > 2:
		print("FILM %s frames=%d max=%.1f ms second=%.1f ms mid=%.1f ms" % [name, ms.size(), ms[-1], ms[-2], ms[ms.size() / 2]])
