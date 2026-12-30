extends SceneTree
## Films the crafting panel over rows that cannot be made: the workbench (the anvil one ore short, another class's snare), the anvil (a worn pickaxe, iron
## short), the relic bench (a boss's call, coins short) and the alchemy table (the herbalist's). For list.txt: script|short/film.gd|--map=new
## --seed=8 --class=<any>. Pictures: OUT/short_<station>.png

var _out: String = ""


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	while main.player == null or main.world == null or main.world.data == null or main.folk == null:
		await physics_frame
	var bag: Inventory = main.player.inventory
	for it: Array in [[&"log", 1], [&"planks", 3], [&"stone_a", 12], [&"ore_copper", 2], [&"ore_iron", 1], [&"hide_worn", 1], [&"money", 12],
			[&"wild_healing", 4], [&"mushroom_a", 3], [&"pickaxe_t1", 1], [&"ingot_iron", 1], [&"ingot_copper", 1]] as Array[Array]:
		var id: StringName = it[0]
		var n: int = it[1]
		bag.add(id, n)
	for s: ItemStack in Gear.all_of(bag):
		if s != null and s.durability > 1:
			s.durability = 1
	await _wait(700)
	main.set_physics_process(false)  # no such station stands there: the window would be shut again
	for kind: StringName in [Crafting.WORKBENCH, Crafting.ANVIL, Crafting.RELIC, Crafting.ALCHEMY] as Array[StringName]:
		var at: Crafting.StationAt = Crafting.StationAt.new()
		at.kind = kind
		at.rect = Rect2i(Vector2i((main.player.sim_position / float(Config.TILE)).floor()), Vector2i.ONE)
		main.open_crafting(at)
		if kind == Crafting.RELIC:  # as a guest of a world where both bosses lie dead and nobody has called
			main.hud.crafting.progress = WorldProgress.new()
			main.hud.crafting.progress.boss_defeated = true
			main.hud.crafting.progress.boss2_defeated = true
			main.hud.crafting.progress.heard_calls = 0
			main.hud.crafting.refresh()
		await _wait(12)
		print("FILM %s: %s" % [kind, ", ".join(main.hud.crafting.recipes.map(func(r: Crafting.Recipe) -> String: return str(r.id)))])
		if not blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/short_%s.png" % [_out, kind])
		main.close_crafting()
		await _wait(4)
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
