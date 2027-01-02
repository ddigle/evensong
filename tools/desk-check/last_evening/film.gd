extends SceneTree
## Films the evening after the last raise (docs/design/life-third.md 4): the dusk with its two notes, the ring as it forms, a turn of the dance, the rest after it,
## and the pot by night when they have gone home. For list.txt:
##   script|film.gd|--third-dungeon --test-altar-tier=3 --class=paladin --map=new --look=ma --seed=2 --weather=clear --test-no-spawns --test-no-creatures
## Pictures: OUT/evening_<dusk | gather | turn | rest | pot>.png. The FILM lines: the day, whether they dance, how many go, whether the pot hangs.
const WHEN: Dictionary[String, int] = {"dusk": Feast.TOLD_AT + 120, "gather": Feast.TURNS_FROM - 60, "turn": Feast.TURNS_FROM + 200, "rest": Feast.TURNS_FROM + Feast.TURN_TICKS - 40,
	"pot": Feast.UNTIL + 1200}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).folk == null or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	main.player.local_input = false
	await _wait(120)
	var land: WorldData = main.world.data
	var p: WorldProgress = main.world_progress()
	main.player.teleport(land.altar_center_px() + Vector2(0.0, Feast.RADIUS + 2.5 * Config.TILE))
	LastEvening.begin(land, 9000)
	p.day = LastEvening.day(land)
	for what: String in WHEN:
		main.day_clock.ticks = WHEN[what] - 120
		await _wait(120)
		print("FILM evening_%s: day=%d dance=%s ring=%d pot=%s | %s" % [what, p.day, main.feast, main.folk._ring.size(), EveningPot.hangs(land, main.day_clock.ticks),
			" / ".join(main.hud._note_texts)])
		if not blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/evening_%s.png" % [out, what])
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
