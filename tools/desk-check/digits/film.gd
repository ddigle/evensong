extends SceneTree
## Films the small numbers over our palest and busiest icons: the bag, the bag beside the merchant (what he pays; the chosen slot is one
## he buys), a chest.
## For list.txt:
##   script|film.gd|--map=new --seed=8 --class=paladin --time=day --weather=clear --test-no-spawns
## Pictures: OUT/bag.png, shop.png, chest.png.
const HAS: Dictionary[StringName, int] = {&"money": 40, &"mushroom_a": 44, &"stone_a": 48, &"ingot_silver": 90, &"ingot_iron": 30, &"hide_worn": 55,
	&"planks": 88, &"ore_iron": 98, &"log": 80, &"ore_copper": 69, &"wild_healing": 34, &"meat": 6}
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null:
		await physics_frame
	var bag: Inventory = _main.player.inventory
	var at: int = 0
	for id: StringName in HAS:
		while bag.stack_at(at) != null:
			at += 1
		bag.slots[at] = ItemStack.new(id, HAS[id], 0)
	bag.changed.emit()
	await _wait(600)
	var shop: Vector2i = Merchant.tile_of(_main.world.data)
	var at_shop: Vector2 = Vector2(shop * Config.TILE) + Vector2(8.0, 26.0)
	print("DIGITS on ground one walks: %s" % Arena.terrain_can_stand(_main.world.data, at_shop))
	_main.player.teleport(at_shop)
	await _wait(60)
	_main.hud.set_open(true)
	await _shot("bag")
	_main.hud.set_open(false)
	for slot: int in bag.hotbar_size:
		if bag.stack_at(slot) != null and bag.stack_at(slot).id == &"ingot_iron":
			bag.select(slot)  # the chosen slot is one he buys: his price stands over its gold frame
	_main.open_shop(shop)
	await _shot("shop")
	_main.close_shop()
	_main.set_physics_process(false)
	var chest: WorldData.Chest = WorldData.Chest.new()
	at = 0
	for id: StringName in HAS:
		chest.slots[at] = ItemStack.new(id, HAS[id], 0)
		at += 1
	_main.hud.chest.class_id = _main.player.class_id()
	_main.hud.chest.world = _main._vow_world()
	_main.hud.chest.open_for(chest, Rect2i(shop, Vector2i(2, 1)), _main.current_map, bag)
	_main.hud.set_open(true)
	await _shot("chest")
	_main.hud.chest.close()
	_main.hud.set_open(false)
	quit()


func _shot(name: String) -> void:
	for i: int in 12:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
