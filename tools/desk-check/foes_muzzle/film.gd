extends SceneTree
## --look=ma: what a foe lets go leaves his bow, his mouth or his hand (art/tall/foe_<kind>, "muzzle" of its attack) and comes onto its line in 40 px. Four of a kind
## round the player, who is not hurt. OUT/<kind>_<00 | 03 | 08>.png: so many ticks after the first shot is there. The lines "FILM <kind>" say of each foe where
## his sheet has it (px from his feet; "small": no figure of his own, "silent": it does not say, and his shot begins on its line).
const SIDES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const KINDS: Dictionary[StringName, float] = {HereticSim.CROSSBOW: 90.0, HereticSim.FIREBOMB: 90.0, HereticSim.ROOT: 72.0}  # how far off they stand (px)
const AFTER: Array[int] = [0, 3, 8]
const ROOM: Vector2i = Vector2i(11, 11)
var _main: Main
var _blind: bool = false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	if View3D.live == null:
		_main.add_child(View3D.new(_main))
	while View3D.live == null or _main.current_map != Config.MAP_DUNGEON:
		await process_frame
	_main.first_dodge.knows = true
	_main.player.teleport(_room(_main.arena_here()))
	await _wait(120)
	for kind: StringName in KINDS:
		await _four(kind)
	print("FILM done")
	quit()


func _four(kind: StringName) -> void:
	var a: Arena = _main.arena_here()
	var at: Vector2 = _main.player.sim_position
	a.heretics.clear()
	await _wait(2)
	for side: Vector2i in SIDES:
		a.spawn_heretic(at + Vector2(MapCam.now.key(side)).normalized() * KINDS[kind], kind)
	for t: int in 400:
		await _wait(1)
		if a.bolts.size() + a.spits.size() + a.bombs.size() > 0:
			break
	var said: PackedStringArray = []
	for v: Heretic in (_main.combat_views[_main.current_map] as CombatView).heretics.values():
		said.append("small" if v.tall == null else "silent" if v.tall.muzzle() == Vector2.INF else str(v.tall.muzzle()))
	print("FILM %s: %d let go, %s" % [kind, a.bolts.size() + a.spits.size() + a.bombs.size(), ", ".join(said)])
	var gone: int = 0
	for after: int in AFTER:
		await _wait(after - gone)
		gone = after
		await _shot("%s_%02d" % [kind, after])
	a.heretics.clear()
	await _wait(120)


## The feet of the first tile with ROOM free tiles round it.
static func _room(a: Arena) -> Vector2:
	for c: Vector2i in a.spawn_cells:
		var free: bool = true
		for y: int in ROOM.y:
			for x: int in ROOM.x:
				free = free and Movement.can_stand(a.data, Arena.spawn_feet(c + Vector2i(x, y) - ROOM / 2))
		if free:
			return Arena.spawn_feet(c)
	print("FILM bad, no room")
	return Arena.spawn_feet(a.spawn_cells[0])


func _wait(n: int) -> void:
	for i: int in n:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _shot(called: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("OUT").path_join(called + ".png"))
