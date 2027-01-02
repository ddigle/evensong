extends SceneTree
## Where the anvil's window opens for one on his way up in silver (CraftingPanel.first_pick): with the iron set and four silver, his weapon; with that made and
## four more, the armour; then the hat; then the pickaxe (or the axe); and with all of it and a talent left to cut in, its two rows under the hat with the
## frame on neither. Some iron is left over all the while. For list.txt: a paladin and a miner.
## Pictures: OUT/<class>_<weapon | armor | hat | tool | talent>.png; and it prints the rows in view and the framed one.
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(30 if _blind else 260)
	var p: Player = _main.player
	var bag: Inventory = p.inventory
	p.gear_on = true
	var own: String = String(Combat.class_weapon(p.class_id()))
	bag.slots[bag.selected] = ItemStack.new(StringName(own + "_t1"), 1, 0)
	bag.wear(ItemStack.new(&"armor_t1", 1, 0))
	bag.wear(ItemStack.new(&"hat_t1", 1, 0))
	for id: StringName in [&"pickaxe", &"axe", &"sickle"] as Array[StringName]:
		if own != String(id) and bag.count_of(id) == 0:
			bag.add(id, 1)
	bag.add(&"ingot_iron", 3)
	bag.add(&"ingot_copper", 3)
	bag.add(&"planks", 8)
	var d: WorldData = _main.current_world().data
	var foot: Vector2i = Aim.feet_cell(p.sim_position)
	d.put_placeable(Rect2i(foot + Vector2i(0, -2), Config.ANVIL_FOOTPRINT), WorldData.PLACEABLE_ANVIL)
	await _wait(8)
	for what: String in ["weapon", "armor", "hat", "tool"]:
		bag.add(&"ingot_silver", 2 if what == "hat" else 4)
		await _wait(4)
		await _open(what)
		_main.craft_row(_main.hud.crafting.selected)
		await _wait(80)
		_main.close_crafting()
		await _wait(60)
	_main.talents.felled[Talents.KINDS[2]] = Config.TALENT_ELITES
	bag.add(&"ingot_silver", 2)
	bag.add(&"crystal_fire", 2)
	await _wait(4)
	await _open("talent")
	quit()


func _open(what: String) -> void:
	_main.open_crafting(Crafting.station_near(_main.current_world().data, _main.player.sim_position))
	await _wait(20)
	var panel: CraftingPanel = _main.hud.crafting
	print("FIRST %s %s: on %s, in view %s" % [_main.player.class_id(), what, panel.selected_recipe().id,
		panel.recipes.slice(panel.first, panel.first + panel.fit()).map(func(r: Crafting.Recipe) -> StringName: return r.id)])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _main.player.class_id(), what])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
