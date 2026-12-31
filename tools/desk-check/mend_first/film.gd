extends SceneTree
## The anvil's list for one who is back from the second dungeon in worn silver, the elites' talents open (CraftingPanel.mends): what is to be mended on top, the
## broken coat first, a line under the three (open); after the first two are mended, their rows where they were (two); opened again, the last alone (again) and
## with nothing left, no line (none); and with no silver, framed on what may be made (poor). For list.txt: a paladin and an archer.
## Pictures: OUT/<class>_<what>.png; and it prints the first rows and the framed one.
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
	var silver: StringName = Vow.silver(p.class_id())
	for r: Crafting.Recipe in Crafting.recipes_for(Crafting.ANVIL):
		for i: Crafting.Ingredient in r.inputs:
			for id: StringName in i.items():
				bag.note_seen(id)
	for kind: StringName in Talents.KINDS:
		_main.talents.felled[kind] = Config.TALENT_ELITES
	bag.slots[bag.selected] = _worn(silver, 40)
	bag.wear(_worn(&"armor_t2", 0))
	bag.wear(_worn(&"hat_t2", 25))
	for pair: Array in [[&"ingot_iron", 6], [&"ingot_copper", 6]]:
		var id: StringName = pair[0]
		var n: int = pair[1]
		bag.add(id, n)
	var d: WorldData = _main.current_world().data
	var foot: Vector2i = Aim.feet_cell(p.sim_position)
	d.put_placeable(Rect2i(foot + Vector2i(0, -2), Config.ANVIL_FOOTPRINT), WorldData.PLACEABLE_ANVIL)
	await _wait(8)
	await _open("poor")
	bag.add(&"ingot_silver", 8)
	await _open("open")
	for i: int in 2:
		_main.craft_row(i)
		await _wait(80)
	await _shot("two")
	await _open("again")
	_main.craft_row(0)
	await _wait(80)
	await _open("none")
	quit()


func _worn(id: StringName, pct: int) -> ItemStack:
	var s: ItemStack = ItemStack.new(id, 1, 0)
	s.durability = s.max_durability() * pct / 100
	return s


func _open(what: String) -> void:
	_main.close_crafting()
	await _wait(4)
	_main.open_crafting(Crafting.station_of_kind_near(_main.current_world().data, _main.player.sim_position, Crafting.ANVIL))
	await _wait(8)
	await _shot(what)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _shot(what: String) -> void:
	var panel: CraftingPanel = _main.hud.crafting
	var ids: PackedStringArray = []
	for r: Crafting.Recipe in panel.recipes.slice(0, 5):
		ids.append(r.id)
	print("MEND_FIRST %s_%s: %d rows, %d in view, on %s, line %s: %s" % [_main.player.class_id(), what, panel.recipes.size(), panel.fit(),
		panel.selected_recipe().id if panel.selected_recipe() != null else &"nothing", panel.rule_rect().size, " ".join(ids)])
	if _blind:
		return
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _main.player.class_id(), what])
