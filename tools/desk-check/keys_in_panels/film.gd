extends SceneTree
## Keys that work with a window open (Main._window_input), each picture before (left) and after (right):
## OUT/shop.png: 4 pressed at the shop's window, he is healed and it is still there; OUT/craft.png: X pressed at the crafting window (C), the other thing is in hand.
var _main: Main
var _blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	var p: Player = _main.player
	_main.first_dodge.knows = true
	p.test_aim = Vector2(60, 20)
	p.inventory.slots[12] = ItemStack.new(&"potion_healing", 3, ItemDB.Grade.COMMON)
	p.inventory.note_seen(&"potion_healing")
	p.inventory.add(&"log", 20)
	await _wait(400)
	p.inventory.select(1)  # so X has something to go back to
	p.inventory.select(0)
	p.vitals.hp = 40
	var shop: Vector2i = Merchant.tile_of(_main.world.data)
	p.teleport(Vector2(shop * Config.TILE) + Vector2(8.0, 26.0))
	await _wait(60)
	_main.open_shop(shop)
	await _pair("shop", &"drink_heal", 90)
	_main.close_shop()
	_press(&"craft_hand")
	await _pair("craft", &"hotbar_swap", 20)
	print("FILM done")
	quit()


func _pair(what: String, key: StringName, after: int) -> void:
	await _wait(20)
	var was: Image = await _picture(what, "before")
	_press(key)
	await _wait(after)
	var now: Image = await _picture(what, "after")
	if _blind:
		return
	var both: Image = Image.create_empty(was.get_width() * 2 + 8, was.get_height(), false, was.get_format())
	both.blit_rect(was, Rect2i(Vector2i.ZERO, was.get_size()), Vector2i.ZERO)
	both.blit_rect(now, Rect2i(Vector2i.ZERO, now.get_size()), Vector2i(was.get_width() + 8, 0))
	both.save_png("%s/%s.png" % [OS.get_environment("OUT"), what])


func _press(key: StringName) -> void:
	for down: bool in [true, false] as Array[bool]:
		var e: InputEventAction = InputEventAction.new()
		e.action = key
		e.pressed = down
		Input.parse_input_event(e)


func _picture(what: String, when: String) -> Image:
	var p: Player = _main.player
	print("FILM %s %s: hp=%d potions=%d hand=%d shop=%s craft=%s" % [what, when, p.vitals.hp, p.inventory.count_of(&"potion_healing"), p.inventory.selected, _main.shop_open(), _main.crafting_open()])
	if _blind:
		return null
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
