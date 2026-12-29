extends SceneTree
## Films the merchant's day (Config.SHOP_LANES, SHOP_DAY_BUYS): what he still buys of a lane on the card, a stack cut short by it, the click after
## it, the same slots with another lane still open. For list.txt:
##   script|film.gd|--bot=wait:1 --map=new --seed=8 --time=9000 --test-no-spawns --test-no-creatures
## Pictures: OUT/limit_<open | cut | refused | herb | dawn>.png
var _out: String = ""
var _blind: bool = false
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).bot == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(90)
	var inv: Inventory = _main.player.inventory
	inv.add(&"log", 64)
	inv.add(&"planks", 6)
	inv.add(&"wild_healing", 9)
	inv.add(&"sword_t1", 1)
	var shop: Vector2i = Merchant.tile_of(_main.world.data)
	_main.player.teleport(Arena.spawn_feet(shop + Vector2i(0, 1)))
	_main.camera.follow()
	await _wait(30)
	_main.open_shop(shop)
	await _over(&"log")
	await _shot("open")
	_main.shop_sell(_slot(&"log"), true)
	await _over(&"log")
	await _shot("cut")
	await _over(&"planks")
	_main.shop_sell(_slot(&"planks"), false)
	await _wait(6)
	await _shot("refused")
	await _over(&"wild_healing")
	await _shot("herb")
	_main.world_progress().pass_time(1, 0)
	_main.hud.shop.queue_redraw()
	_main.hud._note_until.fill(1)
	await _over(&"log")
	await _shot("dawn")
	quit()


func _slot(id: StringName) -> int:
	for i: int in _main.player.inventory.size():
		var s: ItemStack = _main.player.inventory.stack_at(i)
		if s != null and s.id == id:
			return i
	return -1


func _over(id: StringName) -> void:
	var inv: Inventory = _main.player.inventory
	_main.hud.hover_point = Vector2(Hud.slot_origin(_slot(id), inv.hotbar_size, _main.hud.view_size())) + Vector2(9, 9)
	await _wait(20)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	var card: InfoCard.Content = _main.hud.card_now()
	print("FILM limit_%s: card=%s | refused=%s | notes=%s | bought=%s" % [what, card.blocks if card != null else [], _main.hud.refused_now(),
		" / ".join(_main.hud._note_texts), _main.world_progress().bought])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join("limit_%s.png" % what))
