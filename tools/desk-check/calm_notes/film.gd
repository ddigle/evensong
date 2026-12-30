extends SceneTree
## Films what waits for the end of a fight (Hud.calm): in the first dungeon by the heretics' altar, a foe after him, three new entries of the collection, a deed's
## name, what the altar does and a warning. While the foe is there only the warning is said; then the rest, one at a time, the altar's last. For list.txt:
##   script|film.gd|--class=paladin --map=new --seed=8 --test-no-spawns --test-no-creatures
## Pictures: OUT/calm_<n>_<what>.png; on stdout what stood when, s from the foe's end. A note's time is the clock's: the game must run at its own pace.

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _n: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.player.local_input = false
	await _wait(30)
	_main.travel(Config.MAP_DUNGEON)
	var a: Arena = _main.arena_here()
	var altar: Rect2i = DungeonGen.shrine_rect(a.data)
	_main.player.teleport(DungeonGen.arrival_below(altar))
	await _wait(60)
	var hud: Hud = _main.hud
	hud._note_texts.clear()
	hud._note_until.clear()
	hud._kept_back.clear()
	var foe: HereticSim = a.spawn_heretic(_main.player.sim_position + Vector2(72, 24), HereticSim.KNIFE)
	var at: Vector2 = foe.pos
	for i: int in 200:
		if i == 5:
			hud._note_texts.clear()  # what the altar does, said as he came
			hud._note_until.clear()
			hud._prompt_told.clear()
			_main._note_entry(&"take_lamp_fox", 3)
			hud.note_later(NamesKo.FIRST_NAMED.format({"weapon": NamesKo.item_of_deed(&"sword_t1", 0, &"first_ambush", "paladin")}))
			_main._note_entry(&"hunted_ten", 4)
			_main._note_entry(&"take_ash_owl", 5)
			hud.warn("철 검이 곧 부서집니다", 6000)
		foe.pos = at  # he stays where he is
		foe.state = HereticSim.State.CHASE
		await physics_frame
	await _shot("fight")
	foe.hp = 0
	a.heretics.erase(foe)
	var from: int = Time.get_ticks_msec()
	var said: Array[String] = []
	while Time.get_ticks_msec() - from < 40000 and (not hud._kept_back.is_empty() or said.size() < 2 or not hud._note_texts.is_empty()):
		await physics_frame
		for t: String in hud._note_texts:
			if not said.has(t):
				said.append(t)
				print("FILM %.1f s: %s (of %d)" % [(Time.get_ticks_msec() - from) / 1000.0, t, hud._note_texts.size()])
				await _wait(20)
				await _shot("after")
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	_n += 1
	print("FILM %s: %s" % [what, " / ".join(_main.hud._note_texts)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/calm_%d_%s.png" % [_out, _n, what])
