extends SceneTree
## Two that throw flasks, one that shoots and one that runs, all winding up at once in a wide dungeon's room: does one see from where the fire comes?
## For list.txt. Pictures: OUT/flask_<half | late>.png.
const FOES: Dictionary[StringName, Vector2] = {&"firebomb": Vector2(104, -30), &"crossbow": Vector2(-92, -26), &"flagellant": Vector2(-56, 44)}
const SECOND: Vector2 = Vector2(-20, -84)  ## the other flask's
const AT: Dictionary[String, float] = {"half": 0.45, "late": 0.8}

var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	await _wait(30 if blind else 240)
	_main.player.local_input = false
	_main.hud.visible = false
	var a: Arena = _main.arenas[_main.current_map]
	a.heretics.clear()
	var me: Vector2 = _main.player.sim_position
	var all: Array[HereticSim] = [a.spawn_heretic(me + SECOND, HereticSim.FIREBOMB)]
	for kind: StringName in FOES:
		all.append(a.spawn_heretic(me + FOES[kind], kind))
	for name: String in AT:
		await _wind_up(a, all, AT[name])
		paused = true
		await _shot(name)
		paused = false
	quit()


## All of them that share of their wind-up in, at the player.
func _wind_up(a: Arena, all: Array[HereticSim], share: float) -> void:
	for i: int in 6:
		for h: HereticSim in all:
			h.state = HereticSim.State.ATTACK
			h.state_ticks = int(h.telegraph() * share)
			h.attack_at = _main.player.sim_position
			h.attack_dir = h.pos.direction_to(_main.player.sim_position)
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame
		await process_frame  # drawn too: after a picture is saved the game catches up, several ticks in one frame
	print("FLASK %d signs" % DeepWarn.signs(a).size())


func _shot(name: String) -> void:
	for i: int in 4:
		await process_frame
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/flask_%s.png" % [OS.get_environment("OUT"), name])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
