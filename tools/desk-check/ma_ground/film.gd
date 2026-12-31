extends SceneTree
## What lies on the ground in the turned look (--look=ma): the ring of whom a heal goes to (himself, a friend, refused, too far, a fallen one raised), the
## ground a firebomb left burning (from outside, at its rim, in it, as it goes out), and a crossbow's warning over all of it, in the village, on the grass and
## in the dungeon. OUT/<where>_<what>.png
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null or _main.allies.is_empty():
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	_main.player.local_input = false
	for row: Array in [["town", Vector2i(69, 53)], ["grass", Vector2i(60, 74)]]:
		var where: String = row[0]
		var c: Vector2i = row[1]
		await _all(where, Arena.spawn_feet(c))
	_main.travel(Config.MAP_DUNGEON)
	await _wait(400)
	await _all("cave", _main.player.sim_position)
	print("EVENSONG_FILM done")
	quit()


func _all(where: String, at: Vector2) -> void:
	var p: Player = _main.player
	var a: Player = _main.allies[0]
	var there: Vector2 = at + Vector2(32, 0)
	print("EVENSONG_FILM %s stands %s %s" % [where, Arena.terrain_can_stand(p.data, at), Arena.terrain_can_stand(p.data, there)])
	p.teleport(at)
	a.teleport(there)
	await _wait(300)
	p.local_input = true
	p.vitals.hp = 60
	a.vitals.hp = 50
	p.test_aim = Vector2(6, 2)
	await _shot(where + "_heal_self")
	p.test_aim = there - at + Vector2(0, -8)
	await _shot(where + "_heal_friend")
	a.vitals.hp = Config.PLAYER_HP_MAX
	await _shot(where + "_heal_refused")
	p.test_aim = Vector2(-60, -60)
	await _shot(where + "_heal_far")
	a.take_hit(Config.PLAYER_HP_MAX * 2)
	a.teleport(at + Vector2(16, 0))
	await _shot(where + "_raise", 30)
	a.revive_now()
	a.teleport(at + Vector2(-48, 0))
	var arena: Arena = _main.arena_here()
	p.vitals.hp = Config.PLAYER_HP_MAX
	arena._lay_fire(at + Vector2(24, 24), 0, 240)
	await _shot(where + "_fire_out", 40)
	p.teleport(at + Vector2(12, 12))
	await _shot(where + "_fire_rim", 10)
	p.vitals.hp = Config.PLAYER_HP_MAX
	p.teleport(at + Vector2(24, 24))
	await _shot(where + "_fire_in", 10)
	p.teleport(at)
	await _shot(where + "_fire_late", 140)
	await _wait(90)
	# A crossbow aims at him across the fire: its line is over the fire, his own ring and tip.
	arena._lay_fire(at + Vector2(20, 4), 0, 400)
	var h: HereticSim = arena.spawn_heretic(at + Vector2(64, 8), HereticSim.CROSSBOW)
	p.test_aim = Vector2(40, 0)
	for i: int in 6:
		p.vitals.hp = Config.PLAYER_HP_MAX
		await _shot("%s_warned_%d" % [where, i], 24)
	arena.heretics.erase(h)
	p.local_input = false


func _shot(what: String, ticks: int = 8) -> void:
	await _wait(ticks)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
