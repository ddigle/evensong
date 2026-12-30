extends SceneTree
## Films key 3 as the class's page of the collection opens it (Main._look_door, Config.CHOICE_OPENS): the locked slot's card, the choice's panel with both
## shut, the word as the third row opens the first skill, the panel with the second one still shut, the word and the panel at five rows. For list.txt:
##   script|film.gd|--seed=8 --class=paladin --test-no-spawns --test-no-creatures --weather=clear --time=9000 --tag=paladin
## The rows are entered by hand; what opens and what is said is the game's own.
## Pictures: OUT/<tag>_<1_slot | 2_shut | 3_opened | 4_half | 5_told | 6_both>.png
var _out: String = ""
var _blind: bool = false
var _main: Main
var _tag: String = "door"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	for a: String in OS.get_cmdline_user_args():
		_tag = a.trim_prefix("--tag=") if a.begins_with("--tag=") else _tag
	_main.player.local_input = false
	await _wait(120)
	_rows(1)
	await _wait(60)
	var hud: Hud = _main.hud
	hud.set_open(true)
	hud.hover_at(Vector2(Hud.skill_slot_origin(Skills.Slot.CHOICE, _main.player.inventory.hotbar_size, hud.view_size())) + Vector2(5, 5))
	await _wait(10)
	await _shot("1_slot")
	hud.hover_at(Hud.NOWHERE)
	hud.set_open(false)
	await _panel("2_shut", 0)
	await _wait(300)  # the first row's own note is over
	_rows(3)
	await _wait(30)
	await _shot("3_opened")
	await _panel("4_half", 1)
	await _wait(620)
	_rows(5)
	await _wait(720)  # the second is told of as he stands in the altar's light, which he does here, when the rest has been read (Hud.note_later)
	await _shot("5_told")
	await _panel("6_both", 1)
	quit()


func _rows(n: int) -> void:
	for i: int in Collection.page_rows(_main.player.class_id()).slice(0, n):
		_main.world_collection().register(Collection.id_at(i))


func _panel(what: String, row: int) -> void:
	_main.toggle_collection()
	await _wait(10)
	_main.hud.choice.hovered = _main.hud.choice.ids[row]
	await _wait(10)
	await _shot(what)
	_main.close_collection()
	await _wait(10)


func _shot(what: String) -> void:
	var c: ChoicePanel = _main.hud.choice
	var card: InfoCard.Content = _main.hud.card_now()
	print("FILM %s_%s: open=%d key3=%s waits=%s card=%s notes=%s" % [_tag, what, _main.player.skills.door, _main.player.skills.choice,
		[c.says(0), c.says(1)] if c.visible else [], str(card.blocks) if card != null else "", _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _tag, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
