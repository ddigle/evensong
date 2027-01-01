extends SceneTree
## Films foes that notice the player from out of his picture (Woken): a crossbow to the right of it in the first dungeon, then three bloated ones there and one to the left
## in the second: one point for the three. A picture before they wake, one before the mark is due, two with it, and one after. Its lines say how often a waking was heard by
## then (foe_wakes): not the crossbow's, whose own warning comes at once, and once for the three and the one.
## Pictures: OUT/woken_<bow | bloated>_<1_asleep | 2_wakes | 3_mark | 4_mark | 5_after>.png

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	var main: Main = current_scene
	while main.player == null or not main.is_node_ready():
		await physics_frame
	main.player.local_input = false
	await _scene(main, Config.MAP_DUNGEON, "bow", HereticSim.CROSSBOW, [Vector2(142.0, 0.0)])
	await _scene(main, Config.MAP_DUNGEON2, "bloated", HereticSim.BLOATED, [Vector2(138.0, 0.0), Vector2(141.0, -14.0), Vector2(141.0, 14.0), Vector2(-141.0, 0.0)])
	quit()


## `ways`: where they stand from him (px on the ground, as the turned picture shows it).
func _scene(main: Main, map: int, what: String, kind: StringName, ways: Array[Vector2]) -> void:
	main.travel(map)
	main.ensure_combat(map)
	var a: Arena = main.arenas[map]
	a.spawning = false
	a.ambush = null
	a.roamers = null
	var there: Array[int] = []
	there.assign(a.heretics.map(func(h: HereticSim) -> int: return h.id))
	a.remove_heretics(there)
	var p: Player = main.player
	var spots: Array[Vector2] = _stand(p, ways)
	if spots.is_empty():
		print("FILM nowhere to stand: %s" % what)
		return
	for i: int in 90:
		await physics_frame
	var foes: Array[HereticSim] = []
	for at: Vector2 in spots:
		var h: HereticSim = a.spawn_heretic(at, kind)
		h.blind_ticks = 0
		h.stun_ticks = 40  # till the first picture is taken
		foes.append(h)
	await _shot(main, foes, what + "_1_asleep", 20)
	for i: int in 120:
		if not foes.all(Woken.calm):
			break
		await physics_frame
	await _shot(main, foes, what + "_2_wakes", 9)
	await _shot(main, foes, what + "_3_mark", 14)
	await _shot(main, foes, what + "_4_mark", 8)
	await _shot(main, foes, what + "_5_after", 40)


## Puts him where nothing is between him and those places; them. Empty: nowhere.
func _stand(p: Player, ways: Array[Vector2]) -> Array[Vector2]:
	for y: int in p.data.size.y:
		for x: int in p.data.size.x:
			var at: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) * Config.TILE
			var out: Array[Vector2] = []
			for way: Vector2 in ways:
				out.append(at + MapCam.MA.on_map(way))
			if Movement.can_stand(p.data, at) and out.all(func(to: Vector2) -> bool:
					return Movement.can_stand(p.data, to) and Combat.line_clear(p.data, Combat.body_point(at), Combat.body_point(to))):
				p.teleport(at)
				return out
	return []


func _shot(main: Main, foes: Array[HereticSim], what: String, after: int) -> void:
	for i: int in after:
		await physics_frame
	print("FILM %s %s marks=%d heard=%d" % [what, ",".join(foes.map(func(h: HereticSim) -> String:
		return "%s@%d" % [HereticSim.State.keys()[h.state], h.pos.distance_to(main.player.sim_position)])), main.hud.shot_marks.woken.foes.size(),
		Sfx._live.played.get(&"foe_wakes", 0) if Sfx._live != null else 0])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/woken_%s.png" % [_out, what])
