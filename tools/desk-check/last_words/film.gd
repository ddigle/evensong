extends SceneTree
## Films words of the windows that were still misread (docs/design/art.md): the merchant's window, the hat's place with none in the bag and with one, a stone
## wall's card in the bag and at the bench, dead with a bag left behind, and being raised.
## For list.txt:
##   script|film.gd|--map=new --seed=8 --class=paladin --time=day --weather=clear --test-no-spawns --test-no-creatures
## Pictures: OUT/shop.png, hat_none.png, hat_bag.png, wall_bag.png, wall_craft.png, dead.png, raised.png.
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null:
		await physics_frame
	_main.first_dodge.knows = true
	var p: Player = _main.player
	p.local_input = false
	var bag: Dictionary[StringName, int] = {&"log": 6, &"stone_a": 12, &"ore_iron": 1, &"money": 14, &"wild_healing": 4, &"stone_wall": 6}
	for id: StringName in bag:
		p.inventory.add(id, bag[id])
	await _wait(500)
	var h: Hud = _main.hud
	var shop: Vector2i = Merchant.tile_of(_main.world.data)
	p.teleport(Vector2(shop * Config.TILE) + Vector2(8.0, 26.0))
	await _wait(60)
	_main.open_shop(shop)
	await _wait(12)
	await _shot("shop")
	_main.close_shop()
	await _wait(6)
	_main.toggle_tab()
	await _wait(8)
	h._refresh_worn()
	h.hover_at(Rect2(h.worn.slots()[0]).get_center())
	await _shot("hat_none")
	p.inventory.slots[20] = ItemStack.new(&"hat_t1", 1, 0)
	h.hover_at(Rect2(h.worn.slots()[0]).get_center())
	await _wait(3)
	h.hover_at(Rect2(h.worn.slots()[0]).get_center())
	await _shot("hat_bag")
	for i: int in p.inventory.slots.size():
		if p.inventory.slots[i] != null and p.inventory.slots[i].id == &"stone_wall":
			h.hover_at(Vector2(Hud.slot_origin(i, p.inventory.hotbar_size, h.view_size())) + Vector2(8, 8))
			await _shot("wall_bag")
	_main.toggle_tab()
	await _wait(6)
	_main.set_physics_process(false)
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.WORKBENCH
	at.rect = Rect2i(Vector2i((p.sim_position / float(Config.TILE)).floor()), Vector2i.ONE)
	_main.open_crafting(at)
	for i: int in 40:
		if h.crafting.selected_recipe() != null and h.crafting.selected_recipe().output == &"stone_wall":
			break
		h.crafting.move_selection(1)
	await _wait(12)
	await _shot("wall_craft")
	_main.close_crafting()
	h.set_open(false)
	_main.set_physics_process(true)
	await _wait(30)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	p.vitals.life = Vitals.Life.DEAD
	p.vitals.life_ticks = 100
	h.dead_bag = true
	h.canvas.queue_redraw()
	await _shot("dead")
	h.dead_bag = false
	p.vitals.life = Vitals.Life.DOWN
	p.vitals.life_ticks = 300
	h.down_alone = false
	p.vitals.revive_ticks = Config.REVIVE_TICKS / 2
	h.canvas.queue_redraw()
	await _shot("raised")
	quit()


func _shot(name: String) -> void:
	_main.hud.canvas.queue_redraw()
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
