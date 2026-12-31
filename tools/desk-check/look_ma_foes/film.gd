extends SceneTree
## --look=ma: four of a kind come at the player at once, from the picture's right, down, left and up. In each picture every one of them should look at him (the
## one above down, the one on his right to the left), and not jerk round: FILM says how often each one's picture changed. Deer run from him instead: each one
## looks away. OUT/<knife | crossbow | firebomb | hound | deer>_<near | strike>.png
const FIELD: Vector2i = Vector2i(60, 74)
const SIDES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const KINDS: Array[StringName] = [HereticSim.KNIFE, HereticSim.CROSSBOW, HereticSim.FIREBOMB, HereticSim.HOUND]
const FAR_PX: float = 84.0
var _main: Main
var _view: View3D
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
	while View3D.live == null or _main.folk == null:
		await process_frame
	_view = View3D.live
	_main.first_dodge.knows = true
	_main.player.teleport(Arena.spawn_feet(FIELD))
	await _wait(200)
	await _play()
	print("FILM done")
	quit()


func _play() -> void:
	var p: Player = _main.player
	var a: Arena = _main.arena_here()
	for kind: StringName in KINDS:
		a.heretics.clear()
		await _wait(2)
		var ids: Array[int] = []
		for side: Vector2i in SIDES:
			ids.append(a.spawn_heretic(p.sim_position + Vector2(MapCam.now.key(side)).normalized() * FAR_PX, kind).id)
		await _follow(kind, ids)
	a.heretics.clear()
	var herd: Creatures = a.herd
	var deer: Array[int] = []
	for side: Vector2i in SIDES:
		deer.append(herd.spawn(&"deer", p.sim_position + Vector2(MapCam.now.key(side)).normalized() * 40.0).id)
	await _wait(30)
	await _shot("deer_near")
	for i: int in SIDES.size():
		var node: CreatureView = _shown().creatures.get(deer[i])
		if node != null:
			print("FILM   deer %s: row %d%s" % [SIDES[i], node.row, " mirrored" if node.rig.scale.x < 0.0 else ""])


## Two pictures: 25 ticks in, and as the first of them strikes.
func _follow(kind: StringName, ids: Array[int]) -> void:
	var a: Arena = _main.arena_here()
	var changes: Array[int] = [0, 0, 0, 0]
	var was: Array[int] = [-1, -1, -1, -1]
	var struck: bool = false
	for t: int in 150:
		await physics_frame
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		for i: int in ids.size():
			var node: Heretic = _shown().heretics.get(ids[i])
			if node == null:
				continue
			changes[i] += int(was[i] >= 0 and was[i] != node.facing)
			was[i] = node.facing
		if t == 25:
			await _shot(String(kind) + "_near")
		if not struck and t > 25 and a.heretics.any(func(h: HereticSim) -> bool: return h.state == HereticSim.State.ATTACK and h.state_ticks > 6):
			struck = true
			await _shot(String(kind) + "_strike")
	print("FILM   %s: pictures changed %s times, last %s" % [kind, changes, was.map(func(f: int) -> String: return RigData.DIR_NAMES[f])])


func _shown() -> CombatView:
	return _main.combat_views[_main.current_map]


func _shot(what: String) -> void:
	print("FILM ", what)
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), what])


func _wait(n: int) -> void:
	for i: int in n:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame
