extends SceneTree
## Films the crafting card of a row that is short of something: where that is to be had (items/whence.gd, docs/design/gear.md 발굴 "모자란 것은 어디서 나나").
## For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --class=paladin --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/whence_<class>_<bought | sold_out | bar | sealed | crystal | log>.png
const SETS: Array[Array] = [
	# the picture, the station, the row, what is in the bag, whether the merchant has any
	["bought", Crafting.ANVIL, &"sword_t1", [[&"planks", 2]], true], ["sold_out", Crafting.ANVIL, &"sword_t1", [[&"planks", 2]], false],
	["bar", Crafting.ANVIL, &"sword_t1", [[&"planks", 2], [&"ore_iron", 6]], true], ["sealed", Crafting.ANVIL, &"sword_t2", [[&"planks", 2]], true],
	["crystal", Crafting.CIRCLE, &"sword_t1_fire", [[&"sword_t1", 1]], true], ["log", Crafting.WORKBENCH, &"door", [], true]]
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
	await _wait(200)  # the picture comes up out of the dark at the start
	for one: Array in SETS:
		await _look(one)
	quit()


func _look(one: Array) -> void:
	var what: String = one[0]
	var inv: Inventory = _main.player.inventory
	inv.clear()
	for id: StringName in ItemDB.ids():
		inv.note_seen(id)
	inv.add(&"pickaxe", 1)
	var held: Array = one[3]
	for stack: Array in held:
		var id: StringName = stack[0]
		var n: int = stack[1]
		inv.add(id, n)
	var shop: Shop = _main.world_shop()
	shop.refill()
	if not one[4]:
		for id: StringName in shop.stock.keys():
			shop.stock[id] = 0
	var kind: StringName = one[1]
	var stands: Vector2i = Aim.feet_cell(_main.player.sim_position) + Vector2i(1, -1)
	var thing: int = Crafting.STATION_OF.find_key(kind)
	_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, stands, thing))
	_main.open_crafting(Crafting.station_near(_main.world.data, _main.player.sim_position))
	await _wait(3)
	var panel: CraftingPanel = _main.hud.crafting
	var row: StringName = one[2]
	panel.move_selection(panel.recipes.find(Crafting.recipe(row)) - panel.selected)
	await _wait(3)
	print("EVENSONG_FILM %s row=%d: %s" % [what, panel.selected, str(panel.card(_main.player).blocks)])
	await _shot("%s_%s" % [_main.player.class_id(), what])
	_main.close_crafting()
	await _wait(3)


func _wait(frames: int) -> void:
	for i: int in frames:
		await physics_frame


func _shot(what: String) -> void:
	await process_frame
	await process_frame
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join("whence_%s.png" % what))
	print("EVENSONG_FILM shot %s" % what)
