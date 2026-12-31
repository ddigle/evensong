extends SceneTree
## Friends out of the picture (FriendMarks): the small point at its edge toward each who is on their feet, redder for who is low, and the lamp of one who
## lies there. Pictures: OUT/<tag>_far.png, all four out of sight, and OUT/<tag>_near.png, two of them in it. For list.txt.
const FAR: Array[Vector2] = [Vector2(520, 60), Vector2(-560, -40), Vector2(-90, -460), Vector2(180, 520)]  # px in the picture
const NEAR: Array[Vector2] = [Vector2(60, 10), Vector2(-560, -40), Vector2(-90, -460), Vector2(-50, 40)]
const LOW: int = 1
const DOWN: int = 2
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var tag: String = OS.get_cmdline_user_args()[-1].get_slice("=", 1)
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	_main.player.local_input = false
	_main.player.teleport(Arena.spawn_feet(Vector2i(60, 74)))
	for job: String in ["archer", "cleric", "herbalist", "miner"]:
		_main.add_ally(job, false)
	for i: int in 30 if blind else 240:
		await physics_frame
	_main.allies[LOW].vitals.hp = 18
	_main.allies[DOWN].take_hit(Config.PLAYER_HP_MAX * 2)
	for way: String in ["far", "near"]:
		var at: Array[Vector2] = FAR if way == "far" else NEAR
		for i: int in 40:
			for k: int in at.size():
				_main.allies[k].teleport(_main.player.sim_position + MapCam.now.on_map(at[k]))
			_main.allies[LOW].vitals.hp = 18
			_main.allies[DOWN].vitals.life_ticks = Config.DOWN_TICKS / 3
			await physics_frame
		if not blind:
			await _shot("%s_%s" % [tag, way])
		print("AWAY %s %s: standing %d, down %d" % [tag, way, _main.hud.friend_marks.standing.size(), _main.hud.friend_marks.friends.size()])
	quit()


func _shot(name: String) -> void:
	if OS.get_environment("OUT").is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])
