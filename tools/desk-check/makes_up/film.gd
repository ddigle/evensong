extends SceneTree
## The stations for one who is short of what he takes along into a dungeon (CraftingPanel.lacks): the bench with two meals on top (bench), after the last of the
## roast is made, its row where it was (made), the herbalist's table with the same number in a potion's both rows (table), the relic bench's torches (relic),
## and the bench of one who has it all (whole). For list.txt: a paladin, an archer (his snares too) and a herbalist.
## Pictures: OUT/<class>_<what>.png; and it prints the rows with their numbers and the framed one.
const TRIP: Array[Array] = [[&"roast_meat", 4], [&"pot_stew", 2], [&"torch", 12], [&"potion_healing", 5], [&"potion_buff", 2], [&"snare", 3]]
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
	var bag: Inventory = _main.player.inventory
	for r: Crafting.Recipe in Crafting.recipes():
		for i: Crafting.Ingredient in r.inputs:
			for id: StringName in i.items():
				bag.note_seen(id)
	var trip: Inventory = Inventory.new()
	_give(trip, TRIP)
	_main.hud.chest.loadout.went_down(trip)
	_give(bag, [[&"roast_meat", 1], [&"torch", 5], [&"potion_healing", 1], [&"meat", 6], [&"wild_healing", 9], [&"wild_buff", 1], [&"planks", 9], [&"stone_a", 12],
		[&"ingot_copper", 3], [&"hide_worn", 2]] as Array[Array])
	await _at(WorldData.PLACEABLE_WORKBENCH, Config.WORKBENCH_FOOTPRINT, Crafting.WORKBENCH, "bench")
	var roast: Crafting.Recipe = Crafting.recipe(&"roast_meat")
	while _main.hud.crafting.lacks(roast) > 0:
		_main.craft_row(_main.hud.crafting.recipes.find(roast))
		await _wait(20)
	_main.hud.crafting.selected = _main.hud.crafting.recipes.find(roast)
	await _wait(8)
	await _shot("made")
	await _at(WorldData.PLACEABLE_ALCHEMY, Config.ALCHEMY_FOOTPRINT, Crafting.ALCHEMY, "table")
	await _at(WorldData.PLACEABLE_RELIC, Config.RELIC_BENCH_FOOTPRINT, Crafting.RELIC, "relic")
	_give(bag, TRIP)
	await _at(WorldData.PLACEABLE_WORKBENCH, Config.WORKBENCH_FOOTPRINT, Crafting.WORKBENCH, "whole")
	quit()


func _give(to: Inventory, what: Array[Array]) -> void:
	for pair: Array in what:
		var id: StringName = pair[0]
		var n: int = pair[1]
		to.add(id, n)


## Station `value` where the last one stood, opened.
func _at(value: int, size: Vector2i, kind: StringName, what: String) -> void:
	_main.close_crafting()
	await _wait(4)
	var d: WorldData = _main.current_world().data
	var spot: Vector2i = Aim.feet_cell(_main.player.sim_position) + Vector2i(-1, -2)
	d.put_placeable(Rect2i(spot, Vector2i(3, 1)), WorldData.PLACEABLE_NONE)
	d.put_placeable(Rect2i(spot, size), value)
	await _wait(8)
	_main.open_crafting(Crafting.station_of_kind_near(d, _main.player.sim_position, kind))
	await _wait(8)
	await _shot(what)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _shot(what: String) -> void:
	var panel: CraftingPanel = _main.hud.crafting
	var says: PackedStringArray = []
	for r: Crafting.Recipe in panel.recipes:
		says.append("%s%s" % [r.id, " (%d short)" % panel.lacks(r) if panel.lacks(r) > 0 else ""])
	print("MAKES_UP %s_%s: %d rows, %d in view, on %s, line %s: %s" % [_main.player.class_id(), what, panel.recipes.size(), panel.fit(),
		panel.selected_recipe().id if panel.selected_recipe() != null else &"nothing", panel.rule_rect().size, ", ".join(says)])
	if _blind:
		return
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _main.player.class_id(), what])
