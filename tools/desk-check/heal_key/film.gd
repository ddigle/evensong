extends SceneTree
## Films the drink key (● R124): the slot right of the skills with what is left, the key taken in the middle of a blow (its gold frame), the drink with the
## sword still his, its card, the last one gone, and with a controller the bag's card of the button that puts a stack down.
## Pictures: OUT/<have | waits | drinks | after | card | none | dry | dry_off | pad>.png. `dry`: the empty slot as it blinks once the fight is over.
const HEAL: StringName = &"potion_healing"
var _main: Main
var _blind: bool = false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	var p: Player = _main.player
	_main.first_dodge.knows = true
	p.test_aim = Vector2(60, 20)
	p.inventory.slots[12] = ItemStack.new(HEAL, 3, ItemDB.Grade.COMMON)
	p.inventory.slots[13] = ItemStack.new(HEAL, 1, ItemDB.Grade.FINE)
	p.inventory.note_seen(HEAL)
	await _wait(400)
	p.vitals.hp = 72  # the weak one is enough
	await _shot("have")
	Input.action_press(&"use_item")
	await _wait(8)
	Input.action_release(&"use_item")
	Input.action_press(&"drink_heal")
	await _wait(2)
	Input.action_release(&"drink_heal")
	await _shot("waits")
	while p.action_anim != Config.DRINK_ANIM:
		await physics_frame
	await _wait(12)
	await _shot("drinks")
	await _wait(60)
	p.vitals.hp = 30  # and now the strong one
	await _wait(5)
	await _shot("after")
	_main.hud.hover_at(Vector2(Hud.heal_slot_origin(p.inventory.hotbar_size, _main.hud.view_size())) + Vector2(9, 9))
	await _wait(5)
	await _shot("card")
	_main.hud.hover_at(Vector2(200, 100))
	p.inventory.slots[12] = null
	p.inventory.slots[13] = null
	await _key()
	await _shot("none")
	await _wait(200)
	_main.day_clock.set_ticks(Config.DAY_TICKS + 3000)  # by night his empty slot blinks, twice
	while _main.hud._dry_step() == 0:
		await physics_frame
	await _shot("dry")
	while _main.hud._dry_step() % 2 == 1:
		await physics_frame
	await _shot("dry_off")
	p.inventory.slots[12] = ItemStack.new(HEAL, 3, ItemDB.Grade.COMMON)
	Pad.on = true
	_main.hud.toggle_open()
	await _wait(20)
	_main.hud.pad_at = Vector2(Hud.slot_origin(12, p.inventory.hotbar_size, _main.hud.view_size())) + Vector2(9, 9)
	_main.hud.hover_at(_main.hud.pad_at)
	await _wait(5)
	await _shot("pad")
	print("FILM done")
	quit()


func _key() -> void:
	Input.action_press(&"drink_heal")
	await _wait(3)
	Input.action_release(&"drink_heal")


func _shot(what: String) -> void:
	var p: Player = _main.player
	var card: InfoCard.Content = _main.hud.card_now()
	print("FILM %s: hp=%d left=%d shown=%s waits=%s action=%d hand=%s said='%s' card=%s" % [what, p.vitals.hp, Potions.heal_count(p.inventory), _main.hud.heal_shown(),
		p.waits_to_drink(), p.action_anim, p.held_id(), _main.hud.refused_now(), card.blocks if card != null else []])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
