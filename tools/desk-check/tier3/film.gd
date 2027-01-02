extends SceneTree
## Films the altar going up to its third tier (docs/design/life-third.md): the relic bench's row with its card, the moment itself, and the light it has after
## beside the one it had, by night from the same place. For list.txt:
##   script|film.gd|--third-dungeon --altar2 --test-altar-tier=2 --class=paladin --map=new --look=ma --seed=2 --weather=clear --test-no-spawns --test-no-creatures
## Pictures: OUT/tier3_<night_before | line | card | raise_<ticks> | top | night_after>.png
const AT: PackedInt32Array = [20, 60, 120]  # ticks of the raise (AltarRaise.age)


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	out = "" if blind else out
	main.player.local_input = false
	await _wait(120)
	await _night(main)
	await _shot(main, "night_before", out)
	main.day_clock.ticks = Config.DAY_TICKS / 2
	main.world_progress().boss2_defeated = true
	main.world_progress().boss3_defeated = true
	main.player.inventory.add(Config.DEMON_RELIC, 1)
	await _wait(90)
	await _shot(main, "line", out)
	main.toggle_tab()
	await _wait(20)
	var row: int = main.hud.crafting.recipes.find(Crafting.recipe(Config.ALTAR_UPGRADE3))
	if row < 0:
		print("FILM tier3: no such row at hand")
		quit(1)
		return
	main.hud.crafting.selected = row
	await _wait(20)
	await _shot(main, "card", out)
	main.craft_row(row)
	for ticks: int in AT:
		while main.world.raise_view != null and is_instance_valid(main.world.raise_view) and main.world.raise_view.age < ticks:
			await physics_frame
		await _shot(main, "raise_%d" % ticks, out)
	await _wait(120)
	await _shot(main, "top", out)
	await _night(main)
	await _shot(main, "night_after", out)
	quit()


func _night(main: Main) -> void:
	main.day_clock.ticks = Config.DAY_TICKS + Config.NIGHT_TICKS / 2
	await _wait(60)


func _shot(main: Main, what: String, out: String) -> void:
	print("FILM tier3_%s: tier=%d light=%d | %s | %s" % [what, WorldProgress.tier_of(main.world.data), roundi(main.world.safe_zone.radius), " ".join(main.hud.next_step),
		" / ".join(main.hud._note_texts)])
	if out.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/tier3_%s.png" % [out, what])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
