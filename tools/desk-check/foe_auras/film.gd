extends SceneTree
## A priest's shield and heal on the foes (Heretic._show_effects), held in their places about the player. For list.txt.
## Pictures: OUT/<day | night | cave>_<plain | shield | heal | both>_<0..2>.png, three of each a few ticks apart, then _struck.png (an arrow on the shield) and
## _break_<0..3>.png, the shields as they break.
const KINDS: Array[StringName] = [&"knife", &"priest", &"hound", &"crossbow", &"bloated"]
const WHAT: Dictionary[String, Array] = {"plain": [false, false], "shield": [true, false], "heal": [false, true], "both": [true, true]}
var _main: Main
var _out: String = ""
var _blind: bool = false
var _when: String = ""
var _foes: Array[HereticSim] = []
var _at: Array[Vector2] = []


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	var cave: bool = OS.get_cmdline_user_args().has("--start-map=dungeon")
	while cave and _main.current_map != Config.MAP_DUNGEON:
		await process_frame
	_main.camera.lead_on = false
	var a: Arena = _main.arena_here()
	_when = "cave" if cave else "night" if a.night_now() else "day"
	_main.player.teleport(_open(a))
	await _hold(150)
	a.heretics.clear()
	for i: int in KINDS.size():
		_at.append((_main.player.sim_position + MapCam.now.on_map(Vector2(-88 + 44 * i, -28))).round())
		_foes.append(a.spawn_heretic(_at[i], KINDS[i], false))
	for what: String in WHAT:
		for k: int in 3:
			await _hold(10, WHAT[what])
			await _shot("%s_%d" % [what, k])
	await _hold(2, WHAT["shield"])
	for h: HereticSim in _foes:
		a.hit_heretic(h, 3, _main.player.get_instance_id())
	await _hold(2, [], false)
	await _shot("struck")
	for h: HereticSim in _foes:
		a.hit_heretic(h, h.shield + 1, _main.player.get_instance_id())
	for k: int in 4:
		await _hold(4, [], false)
		await _shot("break_%d" % k)
	print("FILM %s done: %s" % [_when, _foes.map(func(h: HereticSim) -> String: return "%s %d/%d" % [h.kind, h.hp, h.shield])])
	quit()


## `ticks` more, each of them where he was put and at nothing; `on`: whether he has a shield, and is being healed.
func _hold(ticks: int, on: Array = [], sets: bool = true) -> void:
	for t: int in ticks:
		_main.player.vitals.reset()
		for i: int in _foes.size():
			_foes[i].pos = _at[i]
			_foes[i].cooldown = 60
			if sets and not on.is_empty():
				_foes[i].shield = 16 if on[0] else 0
				_foes[i].shield_ticks = 600 if on[0] else 0
				_foes[i].heal_ticks = 30 if on[1] else 0
		await physics_frame


func _shot(name: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _when, name])


## The widest open ground near where he came in (a place a foe may come up at).
func _open(a: Arena) -> Vector2:
	var from: Vector2 = _main.player.sim_position
	var best: Vector2 = from
	var most: int = -1
	for k: int in mini(a.spawn_cells.size(), 4000):
		var at: Vector2 = Arena.spawn_feet(a.spawn_cells[k])
		if _main.current_map == Config.MAP_SURFACE and at.distance_to(from) > 600.0:
			continue
		var free: int = 0
		for x: int in range(-110, 111, 22):
			for y: int in [-46, -24, 0, 24] as Array[int]:
				free += int(Arena.terrain_can_stand(a.data, at + MapCam.now.on_map(Vector2(x, y))))
		if free > most:
			most = free
			best = at
	return best
