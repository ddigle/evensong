extends SceneTree
## Films the second dungeon's roaming pack (Roamers): on its way past somebody it has not seen (two pictures close together), and when it has. In the old
## dungeon and (--map=new) the wide one. Then the words of its den: the leader dead, and every den purified.
## Pictures: OUT/roam_<old | new>_<walks0 | walks1 | finds | den | quiet>.png

const OFF_PX: Vector2 = Vector2(170.0, 215.0)  # how far from the leader he stands: past its sight (144), on the screen (240 aside, 135 up)
const SIGHT_PX: float = 150.0  # and from the others, those who see that far

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
var _a: Arena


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
	_a.spawning = true  # it comes only where things come by themselves; _wait keeps the others away
	_a.roamers.wait = 1
	var r: Roamers = _a.roamers
	for i: int in 90 * 60:
		await _wait(1)
		if r.lead != null and r.lead.march.size() > 8 and r.others.all(func(h: HereticSim) -> bool: return h.walking) and _stand(p, r.lead, r.others):
			break
	if r.lead == null:
		print("FILM no pack")
		quit(1)
		return
	await _shot(main, "walks0", 6)
	await _shot(main, "walks1", 25)
	for i: int in 20 * 60:
		p.vitals.hp = Config.PLAYER_HP_MAX
		await _wait(1)
		if r.lead.state == HereticSim.State.ATTACK:
			break
	await _shot(main, "finds", 4)
	r.lead.hp = 0
	r.lead.state = HereticSim.State.DEAD
	await _shot(main, "den", 30)
	for room: Rect2i in Roamers.dens(_a.data, r.stops):
		for c: Vector2i in BuriedRoom.cells(room):
			for e: EditLog.WorldEdit in Purify.edits_for(_a.data, [c] as Array[Vector2i]):
				main.worlds[Config.MAP_DUNGEON2].apply_edit(e)
		p.vitals.hp = Config.PLAYER_HP_MAX
		await _wait(Roamers.LOOK_TICKS + 5)
	await _shot(main, "quiet", 4)
	quit()


## Puts him where he sees `lead` and none of them sees him yet, its way coming nearer. False: nowhere.
func _stand(p: Player, lead: HereticSim, others: Array[HereticSim]) -> bool:
	for y: int in range(-7, 8):
		for x: int in range(-12, 13):
			var at: Vector2 = _middle(Aim.feet_cell(lead.pos) + Vector2i(x, y))
			var off: float = at.distance_to(lead.pos)
			if off >= OFF_PX.x and off <= OFF_PX.y and Movement.can_stand(p.data, at) and at.distance_to(lead.march[8]) < off - Config.TILE \
					and others.all(func(h: HereticSim) -> bool: return at.distance_to(h.pos) >= SIGHT_PX or not Combat.line_clear(p.data, Combat.body_point(at), Combat.body_point(h.pos))) \
					and Combat.line_clear(p.data, Combat.body_point(at), Combat.body_point(lead.pos)):
				p.teleport(at)
				return true
	return false


static func _middle(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE


func _wait(ticks: int) -> void:
	for i: int in ticks:
		_a.spawn_timer = 0
		await physics_frame


func _shot(main: Main, what: String, ticks: int) -> void:
	await _wait(ticks)
	var l: HereticSim = _a.roamers.lead
	print("FILM %s: %s; %d others, notes %s" % [what, "no leader" if l == null else "the leader %s, %.0f px off, after him %s" % [HereticSim.State.keys()[l.state],
		l.pos.distance_to(main.player.sim_position), l.has_target], _a.roamers.others.size(), ", ".join(main.hud._note_texts)])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/roam_%s_%s.png" % [_out, "new" if DungeonSet.of(main.player.data.size).wide else "old", what])
