extends SceneTree
## Films the second dungeon's roaming pack on a day its leader drives bloated ones (Roamers.drives): the line on its way past somebody it has not seen, then one of
## the four felled: it swells, it bursts, and the ones beside it lose HP by it (their numbers), and what is left as they come.
## Pictures: OUT/driven_<old | new>_<1_walks | 2_walks | 3_swells | 4_bursts | 5_after | 6_come>.png

const SIGHT_PX: float = 150.0  # so far from each of them he stands: past their sight (144)
const SCREEN_PX: Vector2 = Vector2(215.0, 105.0)  # and no farther aside and up, all of them well on the picture (240, 135)

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
var _a: Arena
var _ticks: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	var main: Main = current_scene
	while main.player == null or not main.is_node_ready():
		await physics_frame
	var p: Player = main.player
	p.local_input = false
	main.travel(Config.MAP_DUNGEON2)
	main.ensure_combat(Config.MAP_DUNGEON2)
	_a = main.arenas[Config.MAP_DUNGEON2]
	_a.ambush = null
	_a.breath = null
	_a.spawning = true  # it comes only where things come by themselves; _wait keeps the others away
	var r: Roamers = _a.roamers
	r.always = 1
	r.wait = 1
	var stands: bool = false
	for i: int in 50 * 60:  # a line has 90 s
		await _wait(1)
		if r.lead != null and r.lead.march.size() > 8 and r.others.all(func(h: HereticSim) -> bool: return h.walking) and _stand(p, r):
			stands = true
			break
	if not stands:
		print("FILM no pack" if r.lead == null else "FILM nowhere to stand")
		quit(1)
		return
	await _shot(main, "1_walks", 6)
	await _shot(main, "2_walks", 30)
	var line: Array[HereticSim] = r.others.duplicate()
	line.sort_custom(func(m: HereticSim, n: HereticSim) -> bool: return m.pos.distance_to(r.lead.pos) < n.pos.distance_to(r.lead.pos))
	_a.hit_heretic(line[1], 1000, p.get_instance_id())
	await _shot(main, "3_swells", 20)
	await _shot(main, "4_bursts", 16)
	await _shot(main, "5_after", 16)
	for i: int in 3 * 60:
		p.vitals.hp = Config.PLAYER_HP_MAX
		await _wait(1)
	await _shot(main, "6_come", 1)
	quit()


## Puts him where he sees all of them, and none of them sees him yet. False: nowhere.
func _stand(p: Player, r: Roamers) -> bool:
	var all: Array[HereticSim] = [r.lead]
	all.append_array(r.others)
	for y: int in range(-8, 9):
		for x: int in range(-14, 15):
			var at: Vector2 = (Vector2(Aim.feet_cell(r.lead.pos) + Vector2i(x, y)) + Vector2(0.5, 0.5)) * Config.TILE
			if Movement.can_stand(p.data, at) and all.all(func(h: HereticSim) -> bool:
					var off: Vector2 = (h.pos - at).abs()
					return off.length() >= SIGHT_PX and off.x <= SCREEN_PX.x and off.y <= SCREEN_PX.y and Combat.line_clear(p.data, Combat.body_point(at), Combat.body_point(h.pos))):
				p.teleport(at)
				return true
	return false


func _wait(ticks: int) -> void:
	for i: int in ticks:
		_a.spawn_timer = 0
		_ticks += 1
		await physics_frame


func _shot(main: Main, what: String, ticks: int) -> void:
	await _wait(ticks)
	var r: Roamers = _a.roamers
	var hp: Array = r.others.map(func(h: HereticSim) -> String: return "%s %d hp at %s" % [h.kind, h.hp, (h.pos - main.player.sim_position).round()])
	print("FILM %s (%d ticks in): leader %s; %s; bursts hurt %d; he has %d" % [what, _ticks, "none" if r.lead == null else "%d hp at %s" % [r.lead.hp,
		(r.lead.pos - main.player.sim_position).round()], ", ".join(hp), _a.stat("burst_foes"), main.player.vitals.hp])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/driven_%s_%s.png" % [_out, "new" if DungeonSet.of(main.player.data.size).wide else "old", what])
