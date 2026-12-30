extends SceneTree
## A friend with little HP (CombatView.friend_beat): the edge of the bar over them beats. Three stand about the player with 60, 28 and 8 HP, in three
## colours of the edge (CombatView.friend_low: ember, gold, rust red). For list.txt.
## Pictures: OUT/<place>_<colour>_<strong | faint>.png (a beat's two ends); words: each one's HP and beat.

const COLOURS: Dictionary[String, Color] = {"ember": Color8(0xd7, 0x80, 0x4e), "gold": Color8(0xf6, 0xbd, 0x13), "red": Color(0.9, 0.5, 0.38)}
const HP: Array[int] = [60, 28, 8]
const AT: Array[Vector2] = [Vector2(-48, 6), Vector2(44, -14), Vector2(30, 34)]


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or (current_scene as Main).allies.is_empty() or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	var me: Player = main.player
	var place: String = OS.get_cmdline_user_args()[-1].get_slice("=", 1)  # the list's last word: --time=
	for i: int in 30 if blind else 200:
		await physics_frame
	for i: int in main.allies.size():
		main.allies[i].teleport(me.sim_position + AT[i])
	for colour: String in COLOURS:
		CombatView.friend_low = COLOURS[colour]
		for strong: bool in [true, false]:
			var want: int = CombatView.FRIEND_BEATS if strong else 1
			for t: int in 300:
				for i: int in main.allies.size():
					main.allies[i].vitals.hp = HP[i]
				await physics_frame
				if _beat(main.allies[1]) == want:
					break
			await _shot("%s_%s_%s" % [place, colour, "strong" if strong else "faint"])
			print("FRIEND %s %s: %s" % [place, colour, main.allies.map(func(p: Player) -> String: return "%d HP beat %d" % [p.vitals.hp, _beat(p)])])
	quit()


static func _beat(p: Player) -> int:
	var bar: Node = p.get_node_or_null(^"FriendBar")
	var beat: int = bar.get_meta(&"beat", 0) if bar != null else -1
	return beat


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])
