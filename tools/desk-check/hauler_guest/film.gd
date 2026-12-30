extends SceneTree
## Films who carries the load of the day (Hauler) in a session: the host finds him, the guest is far off in the same dungeon and is told which way; then the
## guest stands beside him as he runs, as he digs, and as he falls. For list.txt, two lines that start together. Each window's words tell what it shows: the
## load and the mark over him as that machine has them, and its notes; the guest's should be the host's a moment later, and bad=0.
## Pictures: OUT/<host | guest>_<stands | told | runs | digs | left>.png
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "guest"
	while _main.net.slots().size() < 2 or _main.net.bots.bot == null:
		await physics_frame
	await _wait(60)
	if _who == "host":
		await _lead()
	else:
		await _follow()
	print("FILM %s done, bad=%d" % [_who, _main.net.bad_messages])
	await _wait(120)
	quit()


## The host sets each scene up, the guest's place too, and films it when it has reached the other window.
func _lead() -> void:
	var host: SessionHost = _main.net.host
	for m: NetMember in _main.net.members.values() as Array[NetMember]:
		host.move_to_map(m, Config.MAP_DUNGEON)
	await _wait(120)
	var guest: Player = null
	for m: NetMember in _main.net.members.values() as Array[NetMember]:
		if m != _main.net.local:
			guest = m.player
	var a: Arena = host.arenas[Config.MAP_DUNGEON]
	var h: Hauler = a.hauler
	a.heretics.assign(a.heretics.filter(func(o: HereticSim) -> bool: return o.laden))
	a.spawn_timer = -100000  # nobody else comes
	h.stand_for_test(a, host.world_progress())
	var him: HereticSim = h.him
	_beside(_main.player, a, him, Config.HAULER_SEES_PX + 2.0 * Config.TILE)
	_beside(guest, a, him, Config.HAULER_SEES_PX + 3.0 * Config.TILE)
	await _shot("stands", 60)
	guest.teleport(_far(a, him.pos, Arena.spawn_feet(h.way.end)))
	await _wait(30)
	_beside(_main.player, a, him, Config.HAULER_SEES_PX - Config.TILE)
	while h.does != Hauler.Does.RUNS:
		await physics_frame
	await _shot("told", 20)
	_beside(guest, a, him, 6.0 * Config.TILE)
	await _shot("runs", 20)
	while h.does == Hauler.Does.RUNS:
		await physics_frame
	_beside(guest, a, him, Config.HAULER_FOUND_PX + 1.5 * Config.TILE)
	await _shot("digs", 25)
	a.hit_heretic(him, 9999, _main.player.get_instance_id())
	await _shot("left", 50)


## The guest films what he sees change: him there, running, still again, gone.
func _follow() -> void:
	while _him() == null:
		await physics_frame
	await _shot("stands", 30)
	while _him() == null or not _him().taunted():
		await physics_frame
	await _shot("told", 4)
	while _him() != null and _him().pos.distance_to(_main.player.sim_position) > 8.0 * Config.TILE:
		await physics_frame
	await _shot("runs", 8)
	var was: Vector2 = Vector2.INF
	while _him() != null and _him().pos != was:
		was = _him().pos
		await _wait(6)
	await _shot("digs", 4)
	while _him() != null and _him().alive():
		await physics_frame
	await _shot("left", 40)


## Who has the load on this machine, or lies there without it.
func _him() -> HereticSim:
	for h: HereticSim in _main.arena_here().heretics:
		if h.laden or not h.alive():
			return h
	return null


## Ground farther from `him` than a word is said short, and off the end of his way.
static func _far(a: Arena, him: Vector2, end: Vector2) -> Vector2:
	for i: int in a.data.size.x * a.data.size.y:
		var to: Vector2 = Arena.spawn_feet(Vector2i(i % a.data.size.x, i / a.data.size.x))
		if minf(to.distance_to(him), to.distance_to(end)) > Config.RUNNER_HEARD_PX + 2.0 * Config.TILE and Movement.can_stand(a.data, to):
			return to
	return DungeonGen.arrival_point(a.data)


## `p` `off` px from `him`, in his sight and as far from where he runs as there is room.
static func _beside(p: Player, a: Arena, him: HereticSim, off: float) -> void:
	for k: int in 32:
		var to: Vector2 = him.pos + Vector2(off, 0).rotated(TAU * k / 32.0)
		if Movement.can_stand(a.data, to) and Combat.line_clear(a.data, Combat.body_point(him.pos), Combat.body_point(to)) \
				and (him.march.is_empty() or (him.march[0] - him.pos).dot(to - him.pos) <= 0.0):
			p.teleport(to)
			return


func _shot(what: String, ticks: int) -> void:
	await _wait(ticks)
	var h: HereticSim = _him()
	print("FILM %s %s: %s, lying about %d, notes %s" % [_who, what,
		"nobody" if h == null else "laden %s, mark %s, alive %s, %.0f px off" % [h.laden, h.taunted() or h.flees,
		h.alive(), h.pos.distance_to(_main.player.sim_position)], _main.arena_here().data.drops.size(), ", ".join(_main.hud._note_texts)])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _who, what])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
