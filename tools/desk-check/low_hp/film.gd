extends SceneTree
## Little HP: the screen's red edges (ui/low_hp.gd) in three depths (LowHp.depth 12, 20, 28), at 30 and 10 HP, at a beat's strongest and at rest. For list.txt.
## Pictures: OUT/<day | night>_100.png without; <day | night>_<depth>_<HP>[_rest].png; words: how strong each is.


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	var p: Player = (current_scene as Main).player
	Main.ready_kit(p)
	var place: String = OS.get_cmdline_user_args()[-1].get_slice("=", 1)  # the list's last word: --time=
	for i: int in 30 if blind else 200:
		await physics_frame
	var low: LowHp = (current_scene as Main).hud.low_hp
	await _shot("%s_100" % place)
	for deep: int in [12, 20, 28]:
		LowHp.depth = deep
		for hp: int in [30, 10]:
			for beats: bool in [true, false]:
				p.vitals.hp = hp
				for i: int in 5:
					await physics_frame
				for i: int in 3:  # the long frame after a picture runs those five at once: LowHp has to have looked too
					await process_frame
				low.set_process(false)
				low.modulate.a = LowHp.strength(hp, 0 if beats else 99999)
				await _shot("%s_%d_%d%s" % [place, deep, hp, "" if beats else "_rest"])
				print("LOW %s depth %d, %d HP: seen %s, %.2f" % [place, deep, hp, low.visible, low.modulate.a])
				low.set_process(true)
	quit()


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])
