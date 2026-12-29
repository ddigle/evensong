extends SceneTree
## What a heretic is seen by at night (Embers3D): the kinds that come to the surface, four of each round the player; then five and an elite coming on over the
## field, with a mark of danger on the ground;
## then some behind the player, the altar and what stands there. For list.txt:
##   script|film.gd|--class=paladin --test-no-spawns --test-no-creatures --weather=clear --time=night    (and with --map=new, where the art of the new village is; and by day)
## Pictures: OUT/coal_<round | come | behind>_<old | new><_day>.png.
const KINDS: Array[StringName] = [HereticSim.KNIFE, HereticSim.CROSSBOW, HereticSim.FIREBOMB, HereticSim.FLAGELLANT, HereticSim.PRIEST, HereticSim.HOUND]
const COME: Array[Vector2] = [Vector2(80, 4), Vector2(-92, 26), Vector2(120, 50), Vector2(-46, -48), Vector2(34, 62), Vector2(-140, -30)]

const BEHIND: Array[Vector2] = [Vector2(4, -14), Vector2(-6, -30), Vector2(3, -46), Vector2(70, -26), Vector2(58, -78), Vector2(96, -84)]


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	if DisplayServer.get_name() == "headless" or out.is_empty():
		await _wait(60)
		quit()
		return
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	var main: Main = current_scene
	await _wait(150)
	main.hud.visible = false
	var a: Arena = main.arenas[main.current_map]
	var name: String = ("new" if OS.get_cmdline_args().has("--map=new") or OS.get_cmdline_user_args().has("--map=new") else "old") + ("" if a.night_now() else "_day")
	var at: Vector2 = main.player.sim_position + Vector2(0.0, 40.0)
	var foes: Array[HereticSim] = []
	var where: Array[Vector2] = []
	for i: int in KINDS.size():
		for k: int in 4:
			var h: HereticSim = a.spawn_heretic(at, KINDS[i])
			foes.append(h)
			where.append(at + Vector2(i * 44.0 - 110.0, k * 40.0 - 90.0))
	await _hold(foes, where, 130)
	await _shoot("%s/coal_round_%s.png" % [out, name])
	a.heretics.clear()
	foes.clear()
	where.clear()
	for i: int in KINDS.size():
		var h: HereticSim = a.spawn_heretic(at, KINDS[i], i == 0)
		h.facing = RigData.Dir.WEST if COME[i].x > 0.0 else RigData.Dir.EAST
		foes.append(h)
		where.append(at + COME[i])
	await _hold(foes, where, 130)
	foes[2].state = HereticSim.State.ATTACK
	foes[2].state_ticks = int(foes[2].telegraph() * 0.62)
	foes[2].attack_at = at + Vector2(-24.0, 34.0)
	a.add_pool(at + Vector2(-24.0, 34.0), 20.0, 9000, 9000, 0, true)
	await _hold(foes, where, 12)
	await _shoot("%s/coal_come_%s.png" % [out, name])
	a.heretics.clear()
	a.pools.clear()
	foes.clear()
	where.clear()
	for i: int in BEHIND.size():
		foes.append(a.spawn_heretic(at, KINDS[i % KINDS.size()]))
		where.append(main.player.sim_position + BEHIND[i])
	await _hold(foes, where, 130)
	await _shoot("%s/coal_behind_%s.png" % [out, name])
	print("COAL done ", name)
	quit()


func _hold(foes: Array[HereticSim], where: Array[Vector2], frames: int) -> void:
	for i: int in frames:
		for q: int in foes.size():
			foes[q].pos = where[q]
			foes[q].stuck = 0
			foes[q].cooldown = 30
			if foes[q].state == HereticSim.State.ATTACK:
				foes[q].state_ticks = int(foes[q].telegraph() * 0.62)
			else:
				foes[q].state = HereticSim.State.CHASE
		await process_frame


func _shoot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame
