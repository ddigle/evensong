extends SceneTree
## The merchant's key that sells at once all that was picked up (Main.shop_sweep, Sweep): the first day's bag at his window. Pictures, OUT/<what>.png: "plain" the
## strip with the key and what it brings; "shown" pressed once, what goes and the gold corners on the slots it goes from; "card" the card of the logs, with the
## right click's line; "stays" the logs to stay, the ribbon at the left of their slot, the price still at the right, and pressed once the corners on the rest
## alone; "part" the day's money for wood spent but for a little, pressed twice: what is left and the note; "none" pressed with nothing left to sell.
const BAG: Array = [[&"axe", 1], [&"stone_a", 2], [&"stone_b", 1], [&"wild_healing", 2], [&"seed_healing", 1], [&"log", 12], [&"torch", 1], [&"wild_buff", 2], [&"seed_buff", 1],
	[&"wild_poison", 2], [&"mushroom_b", 1], [&"hide_worn", 2]]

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
	var p: Player = _main.player
	p.local_input = false
	await _wait(20 if _blind else 260)
	_main.shop_on = true
	_fill()
	var him: Vector2i = Merchant.tile_of(_main.world.data)
	p.teleport(Arena.spawn_feet(him + Vector2i(0, 1)))
	_main.camera.follow()
	_main.open_shop(him)
	await _shot("plain")
	_main.shop_sweep()
	await _shot("shown")
	_main.hud.shop.disarm()
	_main.hud.hover_at(_at(&"log"))
	await _shot("card")
	_main.shop_stay(_slot(&"log"))
	_main.hud.hover_at(Hud.NOWHERE)
	_main.shop_sweep()
	await _shot("stays")
	_main.hud.shop.disarm()
	_main.hud.chest.stays = []
	var day: WorldProgress = _main.world_progress()
	day.buy(&"wood", Shop.still_buys(&"log", day) - 10)
	_main.shop_sweep()
	_main.shop_sweep()
	await _shot("part")
	_main.hud._note_texts.clear()
	_main.shop_sweep()
	await _shot("none")
	quit()


func _fill() -> void:
	_main.player.inventory.clear()
	for row: Array in BAG:
		var id: StringName = row[0]
		var n: int = row[1]
		_main.player.inventory.add(id, n)


func _slot(id: StringName) -> int:
	return _main.player.inventory.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == id)


func _at(id: StringName) -> Vector2:
	return Vector2(Hud.slot_origin(_slot(id), _main.player.inventory.hotbar_size, _main.hud.view_size())) + Vector2(5, 5)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	await _wait(12)
	print("SWEEP %s: %s | bag %s | notes %s" % [what, _main.hud.shop.strip_told(), _main.player.inventory.describe(), _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, what])
