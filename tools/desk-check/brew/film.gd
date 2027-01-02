extends SceneTree
## Films the stir at the alchemy table (docs/design/gear.md "젓기", Brew): a healing potion as it heats, at its brightest and stirred, with the frame and the bar of the
## first stirs; the third, which leaves a herb; a buff and a poison potion once he knows it, by their glow alone. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --class=herbalist --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/<one | third | known_buff | known_poison>_<ticks since it was made | stirred_ticks since>.png; the table in the world is beside the window.
const HEATS: PackedInt32Array = [2, 15, 26, 34, 44]
const AFTER: PackedInt32Array = [1, 5, 10, 18, 40]
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _kept: Dictionary[String, Image] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	var data: WorldData = _main.world.data
	var altar: Vector2i = Aim.feet_cell(_main.world.spawn_point(0))
	var at: Crafting.StationAt = null
	for dy: int in range(3, 14):
		for dx: int in range(-9, 10):
			var rect: Rect2i = Rect2i(altar + Vector2i(dx, dy), Config.ALCHEMY_FOOTPRINT)
			var clear: bool = range(rect.size.x).all(func(x: int) -> bool: return data.get_value(WorldData.Layer.PLACEABLE, rect.position + Vector2i(x, 0)) == 0 \
				and Movement.can_stand(data, Arena.spawn_feet(rect.position + Vector2i(x, 0))))
			if at == null and clear and Movement.can_stand(data, Arena.spawn_feet(rect.position + Vector2i(1, 1))):
				for x: int in rect.size.x:  # as an edit: put into the data alone it is there and not drawn
					_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, rect.position + Vector2i(x, 0), WorldData.PLACEABLE_ALCHEMY))
				_main.player.teleport(Arena.spawn_feet(rect.position + Vector2i(1, 1)))
				at = Crafting.station_near(data, _main.player.sim_position)
	var inv: Inventory = _main.player.inventory
	for herb: StringName in Crafting.HERB_OF.values():
		inv.add(herb, 10, ItemDB.Grade.COMMON)
	await _wait(90)
	_main.open_crafting(at)
	await _wait(20)
	await _brew("one", &"potion_healing_common")
	await _brew("", &"potion_healing_common")
	await _brew("third", &"potion_healing_common")
	await _brew("known_buff", &"potion_buff_common")
	await _brew("known_poison", &"potion_poison_common")
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	quit()


func _brew(name: String, id: StringName) -> void:
	var panel: CraftingPanel = _main.hud.crafting
	panel.selected = panel.recipes.find(Crafting.recipe(id))
	_main.craft_row(panel.selected)
	var age: int = 0
	for at: int in HEATS:
		await _wait(at - age)
		age = at
		await _shot(name, "%02d" % at)
	_main.craft_row(panel.selected)
	age = 0
	for at: int in AFTER:
		await _wait(at - age)
		age = at
		await _shot(name, "stirred_%02d" % at)
	print("FILM %s: stirred %d times, %d towards the next, bag %s" % [id, panel.stirs, panel.stirred, _main.player.inventory.describe().left(160)])
	await _wait(60)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(name: String, what: String) -> void:
	if _blind or name.is_empty():
		return
	await RenderingServer.frame_post_draw
	_kept["%s_%s" % [name, what]] = root.get_texture().get_image()
