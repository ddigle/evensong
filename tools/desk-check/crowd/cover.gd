extends "film.gd"
## A foe right before the player, wounded: what is to be done that both are seen? Each scene stands still and is taken once for each of WAYS: as it was; the foe
## left out over the player's figure but for his edge, in red (card.gdshader); his bar under his own feet (Cards3D.low_bars); and both. In the first three
## scenes nobody uses a skill, in the others all five have just cast their signature. In the last two he is about to strike: he stays whole in all of them.
## The line is in cover.txt: the first dungeon's ambush room, with all five classes.
## Pictures: OUT/cover_<scene>_<way>.png; words: OUT/crowd_paladin_pack.txt, where on them everybody is, "!" for who is about to strike.

## How much is left out, whether his edge stays, whether his bar goes down.
const WAYS: Dictionary[String, Vector3] = {"was": Vector3(0.0, 0.0, 0.0), "line": Vector3(0.95, 1.0, 0.0), "bar": Vector3(0.0, 0.0, 1.0), "both": Vector3(0.95, 1.0, 1.0)}
## Who stands where (px from the player), and whether he is about to strike. The first are the ones that hide him.
const SCENES: Array[Array] = [
	[[&"knife", Vector2(0, 3), false], [&"knife", Vector2(38, -20), false], [&"priest", Vector2(-52, -34), false], [&"hound", Vector2(-30, -16), false]],
	[[&"hound", Vector2(2, 6), false], [&"knife", Vector2(-40, 12), false], [&"hound", Vector2(44, 18), false], [&"knife", Vector2(24, -26), false]],
	[[&"crossbow", Vector2(4, 2), false], [&"knife", Vector2(-30, -24), false], [&"flagellant", Vector2(60, -30), false], [&"knife", Vector2(20, -8), false]],
	[[&"flagellant", Vector2(-3, 5), false], [&"priest", Vector2(-36, 22), false], [&"knife", Vector2(34, -26), false], [&"knife", Vector2(-20, -20), false]],
	[[&"flagellant", Vector2(-2, 2), false], [&"knife", Vector2(17, -5), false], [&"knife", Vector2(13, -13), false], [&"crossbow", Vector2(-64, -20), false]],
	[[&"knife", Vector2(1, 1), false], [&"knife", Vector2(-28, 20), false], [&"knife", Vector2(40, 10), false], [&"priest", Vector2(-20, -36), false]],
	[[&"knife", Vector2(3, 5), true], [&"knife", Vector2(-38, -22), false], [&"priest", Vector2(54, -28), false], [&"hound", Vector2(26, -14), false]],
	[[&"flagellant", Vector2(0, 8), true], [&"hound", Vector2(40, -18), false], [&"knife", Vector2(-44, 4), false], [&"knife", Vector2(-16, -22), false]],
]
const SKILLS_FROM: int = 3
## Ticks before the picture: the skills have landed, he has given way (Cards3D.YIELD_SEC) and his card is where he is (GLIDE).
const STILL: int = 70


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or (current_scene as Main).allies.is_empty() or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	_all = [_main.player]
	_all.append_array(_main.allies)
	var out: String = OS.get_environment("OUT")
	if not out.is_empty():
		_log = FileAccess.open("%s/crowd_%s_%s.txt" % [out, _all[0].class_id(), _fight], FileAccess.WRITE)
	SkillAim.on = false
	var middle: Vector2 = _main.player.sim_position
	for p: Player in _all:
		_ready_one(p, _near(p, middle + STANDS[p.class_id()]))
	_main.camera.follow()
	for i: int in 200:
		_keep()
		await process_frame
	var a: Arena = _main.arenas[_main.current_map]
	for n: int in SCENES.size():
		a.heretics.clear()
		a.shots.clear()
		a.splashes.clear()
		a.flasks.clear()
		var foes: Array[HereticSim] = []
		for who: Array in SCENES[n]:
			var kind: StringName = who[0]
			foes.append(a.spawn_heretic(_all[0].sim_position, kind))
			foes[-1].hp = foes[-1].max_hp() * 2 / 3
		for p: Player in _all:
			p.teleport(_near(p, middle + STANDS[p.class_id()]))
			p.skills.resource = 100
			var due: Array[int] = []
			if n >= SKILLS_FROM:
				due = [Skills.Slot.SIGNATURE]
			_due[p] = due
			for slot: int in 4:
				p.skills.start_cooldown(slot, 0)
		_all[0].test_aim = [Vector2(0, 30), Vector2(30, 0), Vector2(0, -30), Vector2(-30, 0)][n % 4]
		var from: int = Engine.get_physics_frames()
		for age: int in STILL:
			while Engine.get_physics_frames() < from + age:
				await physics_frame
			_keep()
			for i: int in foes.size():
				var off: Vector2 = SCENES[n][i][1]
				var strikes: bool = SCENES[n][i][2]
				foes[i].pos = _all[0].sim_position + off
				if strikes and age == STILL - 10:
					foes[i].stun_ticks = 0
					a._start_attack(foes[i], -off)
			if n >= SKILLS_FROM:
				for p: Player in _all:
					_press(p, age, a, middle)
		_let_go()
		paused = true
		for way: String in WAYS:
			if not blind:
				var card: ShaderMaterial = View3D.live.cards._sheet_mat
				card.set_shader_parameter(&"hollow", WAYS[way].x)
				card.set_shader_parameter(&"lined", WAYS[way].y > 0.0)
				View3D.live.cards.low_bars = WAYS[way].z > 0.0
				View3D.live.cards.follow(View3D.live.cards.hero_at, 0.0)  # the view stands still too
				for i: int in 3:
					await process_frame
			await _shot("cover_%d_%s" % [n, way], a)
		for path: String in _shots:
			_shots[path].save_png(path)
		_shots.clear()
		paused = false
		for i: int in 200 if n >= SKILLS_FROM else 10:  # the skills are over
			await physics_frame
	quit()
