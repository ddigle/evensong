extends SceneTree
## Films a new world's first moments (docs/design/life.md "첫날 아침"): the first picture its player sees, the farmer's hello, F at him, and him on his way to
## his work. For list.txt, once for each village (no --time: the clock runs from the first dawn):
##   script|film.gd|--map=new --seed=9 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/morning_<village>_<first | hello | asks | leaves>.png
var _out: String = ""
var _blind: bool = false
var _main: Main
var _name: String = ""


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	while _main.folk == null:
		await physics_frame
	var me: Player = _main.player
	me.local_input = false
	_name = str(Village.Kind.keys()[Village.kind_of(_main.world.data)]).to_lower()
	await _wait(20)
	await _shot("first")
	await _wait(75)
	await _shot("hello")
	await _wait(300)
	var him: VillagerView = _main.folk.views[0]
	me.teleport(him.position + Vector2(20, 2))
	me.aim_sector = Aim.Sector.WEST
	_main.camera.follow()
	await _wait(20)
	_main.talk_to(&"farmer")
	await _wait(60)
	await _shot("asks")
	me.teleport(_main.world.spawn_point(0))
	_main.camera.follow()
	_main.day_clock.set_ticks(_main.folk._waits - 60)
	await _wait(150)
	await _shot("leaves")
	quit()


func _shot(name: String) -> void:
	var him: VillagerView = _main.folk.views[0]
	print("FILM morning_%s_%s: tick=%d | farmer=%s shown=%s says=%s | me=%s" % [_name, name, _main.day_clock.ticks, Aim.feet_cell(him.position), him.visible, him.bubble.lines if him.bubble.talking() else [],
		Aim.feet_cell(_main.player.sim_position)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/morning_%s_%s.png" % [_out, _name, name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
