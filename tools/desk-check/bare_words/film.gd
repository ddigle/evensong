extends SceneTree
## Films the HUD's lines that stood on the bare ground (docs/design/art.md): the held item's and the skill's name, a prayer's words, a downed and a dead
## player's lines. The game stands still and each is laid over it; in a window of 1920x1080, then of 1280x720.
## For list.txt:
##   script|film.gd|--map=new --seed=8 --class=paladin --time=day --weather=clear --test-no-spawns --test-no-creatures --test-at=64,50
## Pictures: OUT/{held,skill,prayer,turn,down,down_help,dead}_{1080,720}.png
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null:
		await physics_frame
	print("EVENSONG_FILM stands %s" % Arena.terrain_can_stand(_main.world.data, _main.player.sim_position))
	_main.player.local_input = false
	await _wait(400)
	var h: Hud = _main.hud
	var v: Vitals = _main.player.vitals
	var says: Dictionary[String, Callable] = {
		"held": func() -> void:
			h._held_name = NamesKo.item(&"planks")
			h._held_until = Time.get_ticks_msec() + 60000,
		"skill": func() -> void:
			h._skill_text = NamesKo.skill(&"guardian_oath")
			h._skill_text_refused = false
			h._skill_text_until = Time.get_ticks_msec() + 60000,
		"prayer": func() -> void: h.show_prayer_prompt(1, 30),
		"turn": func() -> void:
			h.show_prayer_lamps(PackedInt32Array([1, 2, 0, 3]))
			h.show_prayer_turn("cleric"),
		"down": func() -> void: _falls(Vitals.Life.DOWN, true),
		"down_help": func() -> void:
			_falls(Vitals.Life.DOWN, false)
			v.revive_ticks = Config.REVIVE_TICKS / 2,
		"dead": func() -> void:
			_falls(Vitals.Life.DEAD, true)
			h.dead_bag = true,
	}
	for tall: int in [1080, 720] as Array[int]:
		root.size = Vector2i(tall * 16 / 9, tall)
		await _wait(40)
		for what: String in says:
			_main.process_mode = Node.PROCESS_MODE_DISABLED
			says[what].call()
			_main._show_prompt()  # stopped, it does not take down what F did a moment ago
			h.canvas.queue_redraw()
			for i: int in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%d.png" % [OS.get_environment("OUT"), what, tall])
			h._held_until = 0
			h._skill_text_until = 0
			h.prayer_dir = -1
			h.show_prayer_lamps(PackedInt32Array())
			h.show_prayer_turn("")
			h.dead_bag = false
			v.life = Vitals.Life.ALIVE
			v.life_ticks = 0
			v.revive_ticks = 0
			_main.process_mode = Node.PROCESS_MODE_INHERIT
			await _wait(3)
	quit()


func _falls(life: Vitals.Life, alone: bool) -> void:
	_main.player.vitals.life = life
	_main.player.vitals.life_ticks = 100
	_main.hud.down_alone = alone


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
