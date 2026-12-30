extends SceneTree
## Three moments of the foes (docs/loop-fix.md), one a line (--film=<word>). Pictures: OUT/<word>_<n>_<what>_<old|new>.png; a line of words with each on stdout.
##   morning  a night filled to its cap round somebody out on the land (the light lies well inside the village, where none comes up), then day comes: before it, as the first of those too many sets out, and every
##            two seconds after. Words: how many are left of the day's cap, and each one's tile, state, whether it goes, and how far outside the light it is.
##   marks    a flagellant's charge as it warns: at somebody by the light, whose edge ends it, and at the same way off with no light on its way.
##   rubble   the leader's fight with somebody on a broken pillar's rubble, right before it starts over and right after. (--test-boss)
const VIEW: Vector2 = Vector2(215, 100)  # so far to each side one is surely in the picture (px of the map)
const KINDS: Array[StringName] = [HereticSim.KNIFE, HereticSim.KNIFE, HereticSim.FLAGELLANT]
const LAST_SHOTS: int = 7

var _out: String = ""
var _film: String = ""
var _blind: bool = false
var _main: Main
var _n: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--film="):
			_film = arg.get_slice("=", 1)
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.player.local_input = false
	await _wait(150)  # the houses come up
	match _film:
		"morning":
			await _morning(_main.arenas[Config.MAP_SURFACE])
		"marks":
			await _marks(_main.arenas[Config.MAP_SURFACE])
		"rubble":
			await _rubble(_main.boss_fight())
		_:
			print("FILM there is no --film=%s" % _film)
	quit()


## Where the night's come up of itself in the picture round `me`, each farther from him than it sees and from the next.
func _ground(a: Arena, me: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for c: Vector2i in a.spawn_cells:
		var feet: Vector2 = Arena.spawn_feet(c)
		var off: Vector2 = (feet - me).abs()
		if off.x <= VIEW.x and off.y <= VIEW.y and off.length() >= Config.HERETIC_SIGHT_PX + 16.0 and a.stands_ok(feet, [] as Array[Player]) \
				and out.all(func(o: Vector2) -> bool: return o.distance_to(feet) >= 40.0):
			out.append(feet)
	return out


func _morning(a: Arena) -> void:
	var clock: DayClock = _main.day_clock
	clock.set_ticks(DayClock.cycle() - 300)
	var best: Vector2 = Vector2.INF
	var ground: Array[Vector2] = []
	for i: int in range(0, a.spawn_cells.size(), 5):  # where most of them can be in the picture
		var at: Vector2 = Arena.spawn_feet(a.spawn_cells[i])
		var here: Array[Vector2] = _ground(a, at) if a.stands_ok(at, [] as Array[Player]) else ([] as Array[Vector2])
		if here.size() > ground.size():
			ground = here
			best = at
	if ground.size() < a.cap():
		print("FILM no room: %d of %d" % [ground.size(), a.cap()])
		return
	_main.player.teleport(best)
	a.heretics.clear()
	for i: int in mini(a.cap(), ground.size()):
		a.spawn_heretic(ground[i * ground.size() / a.cap()], KINDS[i % KINDS.size()])
	await _wait(200)
	await _shot("night", _who(a))
	a.spawning = true  # and with it who leaves by day; nobody new comes while there are too many
	var waited: int = 0
	while (clock.night() or not a.heretics.any(func(h: HereticSim) -> bool: return h.going_off and h.walking)) and waited < 60 * 25:
		waited += 1
		await _wait(1)
	print("FILM the first sets out %.1f s after the last picture" % (waited / 60.0))
	for i: int in LAST_SHOTS:
		await _shot("day_%02d" % (2 * i), _who(a))
		await _wait(120)


func _who(a: Arena) -> String:
	var parts: PackedStringArray = []
	var me: Vector2 = _main.player.sim_position
	for h: HereticSim in a.heretics:
		if h.alive():
			var off: Vector2 = h.pos - me
			parts.append("%d:%s%s %s%s%s light+%d%s" % [h.id, h.kind, Aim.feet_cell(h.pos), HereticSim.STATE_NAMES[h.state], " LEAVES" if h.going_off else "", " after him" if h.has_target else "",
				roundi(h.pos.distance_to(a.safe.center) - a.safe.radius), "" if absf(off.x) <= 240.0 and absf(off.y) <= 135.0 else " (off the picture)"])
	return "tick=%d %s left=%d cap=%d me=%s [%s]" % [_main.day_clock.ticks, "night" if a.night_now() else "day", a.alive_heretics(), a.cap(), Aim.feet_cell(me), "; ".join(parts)]


func _marks(a: Arena) -> void:
	var px: float = HereticSim.kind_num(HereticSim.FLAGELLANT, "charge_px")
	for lit: bool in [true, false]:
		var placed: bool = false
		for i: int in 96:
			var way: Vector2 = Vector2.from_angle(TAU * i / 96.0)  # out of the light
			var from: Vector2 = a.safe.center + way * (a.safe.radius + 0.45 * px)
			var to: Vector2 = -way if lit else way
			var free: bool = true
			for step: int in range(0, roundi(px) + 1, 4):
				free = free and Movement.can_stand(a.data, from + to * step)
			if not free or not a.stands_ok(from, [] as Array[Player]):
				continue
			placed = true
			a.heretics.clear()
			_main.player.teleport(from + to * (0.45 * px + (8.0 if lit else 0.0)) + to.orthogonal() * 26.0)
			await _wait(60)
			var h: HereticSim = a.spawn_heretic(from, HereticSim.FLAGELLANT)
			h.devout = true  # it begins nothing by itself
			await _wait(20)
			h.devout = false
			h.attack_dir = to
			h.facing = RigData.facing_toward(from, from + to)
			h.state = HereticSim.State.ATTACK
			h.state_ticks = 0
			h.extra_left = 0
			await _wait(h.telegraph() * 2 / 3)
			await _shot("marks_light" if lit else "marks_open", "state=%s@%d marks %.0f of %.0f px, the light's edge %.0f px off" % [HereticSim.STATE_NAMES[h.state], h.state_ticks,
				HereticKindsView.reach(a, h.pos, h.attack_dir, px, true), px, h.pos.distance_to(a.safe.center) - a.safe.radius])
			var farthest: float = 0.0
			for t: int in 60:
				await _wait(1)
				farthest = maxf(farthest, h.pos.distance_to(from))
			print("FILM it charged %.0f px" % farthest)
			break
		if not placed:
			print("FILM no room for the charge, lit %s" % lit)


func _rubble(f: BossFight) -> void:
	if f == null or f.pillars.is_empty():
		print("FILM no pillars here")
		return
	f.set_pillar_hits(0, 99)
	var feet: Vector2 = Arena.spawn_feet(f.pillars[0].tile)
	_main.player.teleport(feet)
	for i: int in 60:
		f.sim.recover = 60
		await _wait(1)
	await _shot("before", _on(f, feet))
	f.reset("film")
	await _wait(2)
	await _shot("after", _on(f, feet))
	await _wait(60)
	await _shot("after_1s", _on(f, feet))


func _on(f: BossFight, feet: Vector2) -> String:
	var p: Player = _main.player
	return "pillar fallen=%s me=%.0f,%.0f, %.0f px from its rubble, stands=%s" % [f.pillars[0].fallen, p.sim_position.x, p.sim_position.y, p.sim_position.distance_to(feet),
		Movement.can_stand(p.data, p.sim_position)]


func _wait(ticks: int) -> void:
	for i: int in ticks:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		_main.player.vitals.invuln_ticks = 6
		await physics_frame


func _shot(what: String, words: String) -> void:
	_n += 1
	print("FILM %s_%d_%s: %s" % [_film, _n, what, words])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%d_%s_%s.png" % [_out, _film, _n, what, "new" if View3D.live.town != null or View3D.live.delve != null else "old"])
