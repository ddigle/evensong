extends SceneTree
## ● R131, --look=ma: four of each kind of heretic in one room of the first dungeon. Those of a kind with two figures (art/tall/foe_<kind>_a and _b) stand there two
## and two; one with none is in his small body. OUT/<kind>_<near | strike>.png: as they come, and as the first of them has his arm up. The lines "FILM <kind>" say who is
## shown by which sheet.
const SIDES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const KINDS: Array[StringName] = [HereticSim.KNIFE, HereticSim.CROSSBOW, HereticSim.FIREBOMB, HereticSim.FLAGELLANT, HereticSim.PRIEST]
const FAR_PX: float = 56.0
const ROOM: Vector2i = Vector2i(9, 9)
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
		a.spawn_heretic(at + Vector2(MapCam.now.key(side)).normalized() * FAR_PX, kind)
	var struck: bool = false
	for t: int in 150:
		await _wait(1)
		if t == 12:
			print("FILM %s: %s" % [kind, ", ".join(shown(_main))])
			await _shot(String(kind) + "_near")
		if not struck and t > 12 and a.heretics.any(func(h: HereticSim) -> bool: return h.state == HereticSim.State.ATTACK and h.state_ticks > 6):
			struck = true
			await _shot(String(kind) + "_strike")
	a.heretics.clear()


## Every foe of the picture with his id and the sheet he is shown by ("small": none).
static func shown(main: Main) -> PackedStringArray:
	var out: PackedStringArray = []
	var by_id: Dictionary[int, Heretic] = (main.combat_views[main.current_map] as CombatView).heretics
	var ids: Array[int] = by_id.keys()
	ids.sort()
	for id: int in ids:
		var tall: TallFoe = by_id[id].tall
		out.append("%d %s" % [id, "small" if tall == null else str(TallSheet._known.find_key(tall.sheet))])
	return out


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


func _shot(what: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), what])
