extends SceneTree
## A foe right before the player: how much of him is to be left out over the player's own figure (Cards3D.WINDOW), so that both are seen? Each scene stands still
## and is taken once for each of WAYS: as it was (0), three strengths, and one that keeps the foe's edge in red. In the scenes with a foe about to strike all of
## them are to be alike: he stays whole. The line is in cover.txt, the first dungeon's ambush room.
## Pictures: OUT/cover_<scene>_<way>.png; words: OUT/cover.txt, where on them everybody is, in px of the flat picture (film.gd's), "!" for who is about to strike.

const WAYS: Dictionary[String, Vector2] = {"was": Vector2(0.0, 0.0), "80": Vector2(0.8, 0.0), "90": Vector2(0.9, 0.0), "95": Vector2(0.95, 0.0), "line": Vector2(0.95, 1.0)}
## Who stands where (px from the player), and whether he is about to strike. The first are the ones that hide him.
const SCENES: Array[Array] = [
	[[&"knife", Vector2(0, 3), false], [&"knife", Vector2(38, -20), false], [&"priest", Vector2(-52, -34), false]],
	[[&"flagellant", Vector2(-3, 5), false], [&"knife", Vector2(-40, 12), false], [&"hound", Vector2(44, 18), false]],
	[[&"crossbow", Vector2(4, 2), false], [&"knife", Vector2(-30, -24), false], [&"flagellant", Vector2(60, -30), false]],
	[[&"hound", Vector2(2, 6), false], [&"hound", Vector2(-36, 22), false], [&"knife", Vector2(34, -26), false]],
	[[&"firebomb", Vector2(-5, 7), false], [&"knife", Vector2(7, 4), false], [&"crossbow", Vector2(-64, -20), false]],
	[[&"priest", Vector2(1, 1), false], [&"knife", Vector2(-28, 20), false], [&"knife", Vector2(40, 10), false]],
	[[&"knife", Vector2(3, 5), true], [&"knife", Vector2(-38, -22), false], [&"priest", Vector2(54, -28), false]],
	[[&"flagellant", Vector2(0, 8), true], [&"hound", Vector2(40, -18), false], [&"knife", Vector2(-44, 4), false]],
]
## Ticks before the picture: long enough that he has given way (Cards3D.YIELD_SEC) and his card is where he is (GLIDE).
const STILL: int = 40
const LOOKS: Array[Vector2] = [Vector2(0, 30), Vector2(30, 0), Vector2(0, -30), Vector2(-30, 0)]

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
	var out: String = OS.get_environment("OUT")
	if not out.is_empty():
		_log = FileAccess.open(out + "/cover.txt", FileAccess.WRITE)
	var p: Player = _main.player
	Main.ready_kit(p)
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
	SkillAim.on = false
	for i: int in 200:
		await process_frame
	var a: Arena = _main.arenas[_main.current_map]
	var home: Vector2 = p.sim_position
	for n: int in SCENES.size():
		a.heretics.clear()
		a.shots.clear()
		p.teleport(home)
		p.test_aim = LOOKS[n % LOOKS.size()]
		var all: Array[HereticSim] = []
		for who: Array in SCENES[n]:
			var kind: StringName = who[0]
			all.append(a.spawn_heretic(home, kind))
		for age: int in STILL:
			await physics_frame
			p.vitals.invuln_ticks = 2
			for i: int in all.size():
				var off: Vector2 = SCENES[n][i][1]
				var strikes: bool = SCENES[n][i][2]
				all[i].pos = p.sim_position + off
				if strikes and age == STILL - 10:
					a._start_attack(all[i], -off)
				elif not strikes:
					all[i].cooldown = 60
		paused = true
		_say("COVER %d me=%s%s" % [n, _at(p.sim_position), "".join(all.map(func(h: HereticSim) -> String:
			return " %s%s=%s" % [h.kind, "!" if h.telegraphing() else "", _at(h.pos)]))])
		if not blind:
			var card: ShaderMaterial = View3D.live.cards._sheet_mat
			for way: String in WAYS:
				card.set_shader_parameter(&"hollow", WAYS[way].x)
				card.set_shader_parameter(&"lined", WAYS[way].y > 0.0)
				for i: int in 3:
					await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/cover_%d_%s.png" % [out, n, way])
		paused = false
	quit()


func _at(p: Vector2) -> String:
	var s: Vector2 = p if View3D.live == null else View3D.live.on_screen(p)
	return "%d,%d" % [s.x, s.y]


func _say(line: String) -> void:
	print(line)
	if _log != null:
		_log.store_line(line)
		_log.flush()
