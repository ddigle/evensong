extends SceneTree
## A friend who lies down in sight: the lamp over them (FriendMarks) is right over their bar, or their name while they are near, and covers neither.
## Pictures: OUT/<tag>_<where>_<bare | named>.png. For list.txt.
const AT: Dictionary[String, Vector2] = {"right": Vector2(40, 0), "up": Vector2(0, -44), "down_left": Vector2(-44, 32)}  # px in the picture
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var tag: String = OS.get_cmdline_user_args()[-1].get_slice("=", 1)
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or (current_scene as Main).allies.is_empty() or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	_main.player.local_input = false
	_main.player.teleport(Arena.spawn_feet(Vector2i(60, 74)))
	for i: int in 30 if blind else 240:
		await physics_frame
	var a: Player = _main.allies[0]
	a.take_hit(Config.PLAYER_HP_MAX * 2)
	for where: String in AT:
		a.teleport(_main.player.sim_position + MapCam.now.on_map(AT[where]))
		for named: bool in [false, true]:
			for i: int in 20:
				a.vitals.life_ticks = Config.DOWN_TICKS / 3
				await physics_frame
			a.show_head_name("Nora", named)
			await _shot("%s_%s_%s" % [tag, where, "named" if named else "bare"])
			print("FRIEND %s %s: down %s, marked %s, named %s" % [tag, where, a.vitals.life == Vitals.Life.DOWN, _main.hud.friend_marks.friends.has(a), a.head_name != null and a.head_name.visible])
	quit()


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])
