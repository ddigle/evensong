extends SceneTree
## How much of the light people take (View3D.DEEP_MOST in a wide dungeon, Town3D.DAY_LIFT by day): a paladin, a cleric and a herbalist side by side in the same
## places, before (everything the lamps give, no lift) and after. The time stands still between the two. For list.txt:
##   script|film.gd|--map=new --class=paladin --test-no-spawns --test-no-creatures --weather=clear --time=day
##   script|film.gd|--map=new --class=paladin --test-no-spawns --test-no-creatures --start-map=dungeon
## Pictures: OUT/light_<surface_day | dungeon | ...>_<place>_<before | after>.png; and it prints what the lamps give on each of them.
const FOLK: PackedStringArray = ["cleric", "herbalist"]
const ASIDE: Array[float] = [0.0, -28.0, 28.0]
const PLACES: Array[Vector2] = [Vector2(0, 26), Vector2(-70, 60), Vector2(60, 90)]  # from where one starts (px)
var _out: String = ""
var _blind: bool = false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	var main: Main = current_scene
	await _wait(260)
	if _blind:
		quit()
		return
	var view: View3D = View3D.live
	View3D.held = true
	main.hud.visible = false
	var all: Array[Player] = [main.player]
	for c: String in FOLK:
		all.append(main.add_ally(c, false))
	await _wait(60)
	var home: Vector2 = main.player.position
	var name: String = Config.MAP_NAMES[main.current_map]
	if main.current_map == Config.MAP_SURFACE:
		name += "_%s_%s" % ["night" if view._hour > 0.9 else "day" if view._hour < 0.1 else "dusk", str(Weather.Kind.keys()[main.weather().kind()]).to_lower()]
	for p: Player in all:
		p.process_mode = Node.PROCESS_MODE_DISABLED
		p.smooth_draw = false
	main.set_physics_process(false)
	Engine.time_scale = 0.0
	for i: int in PLACES.size():
		for k: int in all.size():
			all[k].sim_position = home + PLACES[i] + Vector2(ASIDE[k], 0.0)
			all[k].position = all[k].sim_position.round()
			all[k].character.direction = RigData.Dir.SOUTH
		main.camera.position = main.player.position
		for after: bool in [false, true]:
			CliOptions.current().test_hero_light = -1.0 if after or view.delve == null else 0.0  # elsewhere there was a bound before
			view.lift = view.town.lift() if after and view.town != null else 1.0
			if not after:
				for p: Player in all:
					view.cards._of[p].mesh.set_instance_shader_parameter(&"calm", 1.0)
			await _wait(12)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/light_%s_%d_%s.png" % [_out, name, i, "after" if after else "before"])
			var said: PackedStringArray = []
			for p: Player in all:
				var calm: float = view.cards._of[p].mesh.get_instance_shader_parameter(&"calm")
				said.append("%.2f x %.2f" % [view.light_on(p.position, view.get_tree().get_nodes_in_group(View3D.DEEDS), {}, INF, true, p == main.player).x, calm])
			print("FILM light_%s_%d after=%s: the lamps give, and he takes of it: %s" % [name, i, after, ", ".join(said)])
	CliOptions.current().test_hero_light = -1.0
	quit()


func _wait(n: int) -> void:
	for i: int in n:
		await process_frame
